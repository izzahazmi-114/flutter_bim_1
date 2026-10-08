import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/shop_item.dart';
import '../models/sign_mode.dart';
import '../services/account.dart';
import '../services/coop_sprint_game.dart';
import '../services/duel_service.dart';
import '../services/duel_watcher.dart';
import '../services/true_false_game.dart';
import '../services/user_data.dart';
import '../widgets/duel_widgets.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/user_avatar.dart';
import 'duel_routes.dart';
import 'duel_result_screen.dart';
import 'login_screen.dart';

/// Friend Duel home: create a duel, join one with a code, and see past duels.
class DuelScreen extends StatefulWidget {
  const DuelScreen({super.key});

  @override
  State<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends State<DuelScreen> {
  final _code = TextEditingController();
  DuelGame _game = DuelGame.quiz;
  SignMode _mode = SignMode.alphabet;
  SignMode _coopMode = SignMode.alphabet;
  bool _busy = false;
  String? _joinError;
  Future<List<Duel>>? _duels;

  @override
  void initState() {
    super.initState();
    if (Account.instance.signedIn) _duels = DuelService.mine();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    DuelWatcher.instance.check();
    final next = DuelService.mine();
    setState(() => _duels = next);
    await next.then((_) {}, onError: (_) {});
  }

  Future<void> _create(DuelGame game, SignMode mode) async {
    setState(() => _busy = true);
    try {
      final duel = await DuelService.start(game, mode);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => duelGameScreen(duel)));
    } catch (e) {
      _snack(
        e is PostgrestException && (e.code == 'PGRST202' || e.code == 'PGRST204' || e.code == '23514')
            ? 'Friend Duel isn\'t fully set up yet (run the supabase/011–016 SQL files).'
            : 'Could not create a duel. Check your internet connection.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
      if (mounted) _refresh();
    }
  }

  Future<void> _join() async {
    final code = _code.text.trim().toUpperCase();
    if (code.length != 6) {
      setState(() => _joinError = 'Codes have 6 letters and numbers');
      return;
    }
    setState(() {
      _busy = true;
      _joinError = null;
    });
    try {
      final id = await DuelService.join(code);
      final duel = await DuelService.fetch(id);
      _code.clear();
      if (!mounted) return;
      await _open(duel);
    } on PostgrestException catch (e) {
      setState(() => _joinError = e.message);
    } catch (_) {
      setState(() => _joinError = 'Could not join. Check your internet connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Play it if it's still my turn, otherwise see the result.
  Future<void> _open(Duel duel) async {
    final myTurn = duel.me != null && !duel.me!.finished;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => myTurn ? duelGameScreen(duel) : DuelResultScreen(duelId: duel.id)));
    if (mounted) _refresh();
  }

  void _snack(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('⚔️ Friend Duel')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Account.instance,
          builder: (context, _) {
            if (!Account.instance.signedIn) return _loginPrompt(context);
            _duels ??= DuelService.mine();
            return _hub(context);
          },
        ),
      ),
    );
  }

  Widget _loginPrompt(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const _Hero(),
        const SizedBox(height: 20),
        Text(
          'Log in to duel your friends',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          'Duels are saved to your account, so your friend can play the same questions on their phone.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 18),
        GlowButton(
          label: 'Log in',
          icon: Icons.login_rounded,
          colors: const [duelRed, duelPurple],
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
        ),
      ],
    );
  }

  Widget _hub(BuildContext context) {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const _Hero(),
          const SizedBox(height: 16),
          _Section(
            emoji: '🆕',
            title: 'Start a duel',
            subtitle: 'Play first, then send the code to a friend',
            child: Column(
              children: [
                Row(
                  children: [
                    for (final (i, game) in DuelGame.values.where((g) => g != DuelGame.coop).indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ModeChip(
                          emoji: game.emoji,
                          label: game.title,
                          selected: _game == game,
                          onTap: () => setState(() => _game = game),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(switch (_game) {
                  DuelGame.quiz => '10 signs · pick the meaning fast',
                  DuelGame.memory => '${DuelService.memoryPairs} pairs · fewer moves wins',
                  DuelGame.speedrun => '${DuelService.speedRunWords} fingerspelled words · most points wins',
                  DuelGame.truefalse => '${TrueFalseGame.seconds} seconds · same cards · most points wins',
                  DuelGame.coop => '',
                }, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                if (_game == DuelGame.quiz || _game == DuelGame.memory)
                  Row(
                    children: [
                      for (final (i, (mode, emoji, label)) in [
                        (SignMode.alphabet, '🔤', 'ABC'),
                        (SignMode.number, '🔢', '123'),
                        (SignMode.word, '💬', 'Words'),
                      ].indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _ModeChip(
                            emoji: emoji,
                            label: label,
                            selected: _mode == mode,
                            onTap: () => setState(() => _mode = mode),
                          ),
                        ),
                      ],
                    ],
                  ),
                const SizedBox(height: 12),
                GlowButton(
                  label: _busy ? 'Please wait…' : 'Create & play',
                  icon: Icons.bolt_rounded,
                  colors: const [duelRed, duelPurple],
                  onPressed: _busy ? null : () => _create(_game, _mode),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            emoji: '🤝',
            title: 'Team up',
            subtitle: 'Play together, not against each other',
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(gradient: coopGradient, borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    children: [
                      const Text('🎯', style: TextStyle(fontSize: 30)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Sign ${CoopSprint.goal} signs together in '
                          '${(CoopSprint.seconds * 2 / 60).round()} minutes — '
                          '${CoopSprint.seconds.round()} seconds each, whenever you like. 📷',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final (i, (mode, emoji, label)) in [
                      (SignMode.alphabet, '🔤', 'ABC'),
                      (SignMode.number, '🔢', '123'),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ModeChip(
                          emoji: emoji,
                          label: label,
                          selected: _coopMode == mode,
                          gradient: coopGradient,
                          onTap: () => setState(() => _coopMode = mode),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                GlowButton(
                  label: _busy ? 'Please wait…' : 'Create & play first',
                  icon: Icons.groups_rounded,
                  colors: const [coopBlue, coopTeal],
                  onPressed: _busy ? null : () => _create(DuelGame.coop, _coopMode),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            emoji: '🔑',
            title: 'Join with a code',
            subtitle: 'Got a code from a friend? Type it here',
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    textAlign: TextAlign.center,
                    textCapitalization: TextCapitalization.characters,
                    autocorrect: false,
                    enableSuggestions: false,
                    maxLength: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
                      TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
                    ],
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 6),
                    decoration: InputDecoration(
                      hintText: 'ABC123',
                      counterText: '',
                      errorText: _joinError,
                      errorMaxLines: 2,
                      filled: true,
                      fillColor: duelPurple.withValues(alpha: 0.06),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: duelPurple, width: 2),
                      ),
                    ),
                    onSubmitted: (_) => _join(),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 58,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: duelPurple,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _busy ? null : _join,
                    child: const Text('Join', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('My duels', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          FutureBuilder<List<Duel>>(
            future: _duels,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snap.hasError) {
                return Text("Couldn't load your duels. Pull down to try again.", style: theme.textTheme.bodyMedium);
              }
              final duels = snap.data!;
              if (duels.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      const Mascot(size: 80, character: MascotCharacter.bima, mood: MascotMood.sleepy),
                      Text('No duels yet — start one!', style: theme.textTheme.bodyMedium),
                    ],
                  ),
                );
              }
              return Column(
                children: [for (final (i, d) in duels.indexed) _DuelTile(duel: d, index: i, onTap: () => _open(d))],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Red-purple banner: you vs a friend, with a pulsing VS.
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final account = Account.instance;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 18),
      decoration: BoxDecoration(gradient: duelGradient, borderRadius: BorderRadius.circular(28)),
      child: Column(
        children: [
          const Text(
            'Friend Duel',
            style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
          ),
          Text(
            'Same game, same signs. Best score wins!',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: account.signedIn
                    ? DuelSide(name: account.name, avatarUrl: account.avatarUrl, isMe: true, status: 'Ready!')
                    : const Mascot(size: 90, mood: MascotMood.wink),
              ),
              const VsBadge(),
              // Bima, Bimo's twin, stands in for the friend: the rival.
              const Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Mascot(size: 90, character: MascotCharacter.bima, mood: MascotMood.firedUp),
                    Text(
                      'Your friend',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.emoji, required this.title, required this.subtitle, required this.child});

  final String emoji;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 8),
              Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
            ],
          ),
          Text(subtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
    this.gradient = duelGradient,
  });

  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          gradient: selected ? gradient : null,
          color: selected ? null : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: selected ? Colors.white : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A past or open duel: both avatars, the score and what's going on.
class _DuelTile extends StatelessWidget {
  const _DuelTile({required this.duel, required this.index, required this.onTap});

  final Duel duel;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final me = duel.me;
    final them = duel.opponent;
    final myTurn = me != null && !me.finished;
    final coop = duel.isCoop;
    final (label, color) = switch (duel.outcome) {
      DuelOutcome.won when coop => ('🎯 Goal!', const Color(0xFF16A34A)),
      DuelOutcome.lost when coop => ('${duel.teamTotal}/${CoopSprint.goal}', coopBlue),
      DuelOutcome.won => ('🏆 You won', const Color(0xFF16A34A)),
      DuelOutcome.lost => ('You lost', duelRed),
      DuelOutcome.draw => ('🤝 Draw', const Color(0xFFF59E0B)),
      DuelOutcome.waiting when myTurn => ('▶ Your turn!', duelPurple),
      DuelOutcome.waiting when them == null => (duel.joinable ? '📨 Code ${duel.code}' : 'Expired', Colors.grey),
      DuelOutcome.waiting => ('⏳ Waiting', Colors.grey),
    };
    final category = switch (duel.game == DuelGame.speedrun || duel.game == DuelGame.truefalse ? null : duel.mode) {
      null => duel.game == DuelGame.truefalse ? 'Mixed' : 'Letters',
      SignMode.alphabet => '🔤 ABC',
      SignMode.number => '🔢 123',
      SignMode.word => '💬 Words',
    };
    final delay = 60 * index.clamp(0, 8);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: delay + 350),
      curve: Interval(delay / (delay + 350), 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(30 * (1 - t), 0), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: myTurn ? (coop ? coopBlue : duelPurple) : theme.colorScheme.outline,
              width: myTurn ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  UserAvatar(
                    name: me?.name ?? 'You',
                    url: Account.instance.avatarUrl,
                    frame: UserData.instance.worn(ShopKind.frame)?.id,
                    size: 38,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      coop ? '+' : 'vs',
                      style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w900),
                    ),
                  ),
                  UserAvatar(name: them?.name ?? '', url: them?.avatarUrl, size: 38, empty: them == null),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          them == null
                              ? (coop ? 'Waiting for a teammate' : 'Waiting for a friend')
                              : coop
                              ? 'Team with ${them.name}'
                              : them.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          coop && me?.finished == true && them?.finished == true
                              ? '${duel.game.emoji} $category · team ${duel.teamTotal}/${CoopSprint.goal}'
                              : me?.finished == true && them?.finished == true
                              ? '${duel.game.emoji} $category · ${me!.score} – ${them!.score}'
                              : '${duel.game.emoji} ${duel.game.title} · $category',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
