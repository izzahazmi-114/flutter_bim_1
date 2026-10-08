import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sign_mode.dart';
import '../services/account.dart';
import '../services/duel_service.dart';
import '../services/friends.dart';
import '../widgets/duel_widgets.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/user_avatar.dart';
import 'duel_routes.dart';
import 'login_screen.dart';

const _blue = Color(0xFF0EA5E9);
const _violet = Color(0xFF8B5CF6);
const _gradient = LinearGradient(colors: [_blue, _violet], begin: Alignment.topLeft, end: Alignment.bottomRight);

/// Friends: your friend code, adding friends, requests, challenges from
/// friends, and everyone's streak and XP. Challenge a friend to a duel
/// without sending a code.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

typedef _Data = ({String code, List<Friend> friends, List<DuelInvite> invites});

class _FriendsScreenState extends State<FriendsScreen> {
  final _codeField = TextEditingController();
  Future<_Data>? _data;
  bool _busy = false;
  String? _addError;

  @override
  void initState() {
    super.initState();
    if (Account.instance.signedIn) _data = _load();
  }

  @override
  void dispose() {
    _codeField.dispose();
    super.dispose();
  }

  Future<_Data> _load() async {
    final (code, friends, invites) = await (Friends.myCode(), Friends.list(), Friends.invites()).wait;
    return (code: code, friends: friends, invites: invites);
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _data = next);
    await next.then((_) {}, onError: (_) {});
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _add() async {
    final code = _codeField.text.trim().toUpperCase();
    if (code.length != 6) {
      setState(() => _addError = 'Friend codes have 6 letters and numbers');
      return;
    }
    setState(() {
      _busy = true;
      _addError = null;
    });
    try {
      final friendsNow = await Friends.add(code);
      _codeField.clear();
      _snack(friendsNow ? 'You\'re friends now! 🎉' : 'Request sent — they\'ll see it in their Friends.');
      await _refresh();
    } on PostgrestException catch (e) {
      setState(() => _addError = e.message);
    } catch (_) {
      setState(() => _addError = 'Could not add. Check your internet connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    try {
      await action();
      if (done != null) _snack(done);
    } catch (_) {
      _snack('Something went wrong. Check your internet connection.');
    }
    await _refresh();
  }

  Future<void> _challenge(Friend friend) async {
    final choice = await showModalBottomSheet<(DuelGame, SignMode)>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _ChallengeSheet(friend: friend),
    );
    if (choice == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final duel = await DuelService.start(choice.$1, choice.$2);
      await Friends.invite(duel.id, friend.userId);
      if (!mounted) return;
      _snack('${friend.name} will see your challenge. Play your turn first!');
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => duelGameScreen(duel)));
    } catch (_) {
      _snack('Could not start the challenge. Check your internet connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    _refresh();
  }

  Future<void> _accept(DuelInvite invite) async {
    setState(() => _busy = true);
    try {
      final id = await DuelService.join(invite.code);
      final duel = await DuelService.fetch(id);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => duelGameScreen(duel)));
    } on PostgrestException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('Could not join. Check your internet connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('👥 Friends')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Account.instance,
          builder: (context, _) {
            if (!Account.instance.signedIn) return _loginPrompt(context);
            _data ??= _load();
            return RefreshIndicator(
              onRefresh: _refresh,
              child: FutureBuilder<_Data>(
                future: _data,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) return _error(context);
                  return _body(context, snap.data!);
                },
              ),
            );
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
        const Center(child: Mascot(size: 110, mood: MascotMood.love)),
        const SizedBox(height: 12),
        Text(
          'Log in to add friends',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        const Text(
          'See each other\'s streaks and challenge friends to duels.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),
        GlowButton(
          label: 'Log in',
          icon: Icons.login_rounded,
          colors: const [_blue, _violet],
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
        ),
      ],
    );
  }

  Widget _error(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Center(child: Mascot(size: 100, mood: MascotMood.oops)),
        const SizedBox(height: 12),
        const Text(
          'Couldn\'t load your friends.\nCheck your internet connection, then pull down to try again.\n\n'
          '(If this keeps happening, supabase/017_shop_friends_classes.sql may not be set up yet.)',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Center(child: FilledButton(onPressed: _refresh, child: const Text('Try again'))),
      ],
    );
  }

  Widget _body(BuildContext context, _Data data) {
    final theme = Theme.of(context);
    final friends = data.friends.where((f) => f.status == FriendStatus.friends).toList();
    final incoming = data.friends.where((f) => f.status == FriendStatus.incoming).toList();
    final outgoing = data.friends.where((f) => f.status == FriendStatus.outgoing).toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _CodeCard(code: data.code),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _codeField,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                maxLength: 6,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
                  TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
                ],
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 5),
                decoration: InputDecoration(
                  hintText: 'Friend\'s code',
                  hintStyle: const TextStyle(fontSize: 15, letterSpacing: 0, fontWeight: FontWeight.w600),
                  counterText: '',
                  errorText: _addError,
                  errorMaxLines: 2,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onSubmitted: (_) => _add(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 58,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _violet,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _busy ? null : _add,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Add', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
        if (data.invites.isNotEmpty) ...[
          const SizedBox(height: 16),
          _heading(context, '⚔️ Challenges', '${data.invites.length}'),
          for (final invite in data.invites)
            _InviteTile(
              invite: invite,
              onPlay: _busy ? null : () => _accept(invite),
              onDismiss: () => _run(() => Friends.dismiss(invite.duelId)),
            ),
        ],
        if (incoming.isNotEmpty) ...[
          const SizedBox(height: 16),
          _heading(context, '📨 Friend requests', '${incoming.length}'),
          for (final f in incoming)
            _FriendTile(
              friend: f,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Decline',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => _run(() => Friends.respond(f.userId, accept: false)),
                  ),
                  FilledButton(
                    onPressed: () => _run(
                      () => Friends.respond(f.userId, accept: true),
                      done: 'You and ${f.name} are friends now! 🎉',
                    ),
                    child: const Text('Accept'),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 16),
        _heading(context, '👥 Friends', '${friends.length}'),
        if (friends.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                const Mascot(size: 80, mood: MascotMood.wink),
                Text(
                  'No friends yet — share your code above!',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        for (final f in friends)
          _FriendTile(
            friend: f,
            onLongPress: () => _confirmRemove(f),
            trailing: FilledButton.tonalIcon(
              onPressed: _busy ? null : () => _challenge(f),
              icon: const Icon(Icons.sports_kabaddi_rounded, size: 18),
              label: const Text('Challenge'),
            ),
          ),
        if (outgoing.isNotEmpty) ...[
          const SizedBox(height: 16),
          _heading(context, '⏳ Waiting for them to accept', '${outgoing.length}'),
          for (final f in outgoing)
            _FriendTile(
              friend: f,
              trailing: TextButton(
                onPressed: () => _run(() => Friends.remove(f.userId)),
                child: const Text('Cancel'),
              ),
            ),
        ],
        if (friends.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Long-press a friend to remove them.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  Widget _heading(BuildContext context, String title, String count) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(color: _violet.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
            child: Text(count, style: const TextStyle(color: _violet, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRemove(Friend f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${f.name}?'),
        content: const Text('You can add each other again with your friend codes.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok == true) await _run(() => Friends.remove(f.userId));
  }
}

/// The user's friend code in big tiles, with copy.
class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: _gradient, borderRadius: BorderRadius.circular(24)),
      child: Column(
        children: [
          const Text(
            'My friend code',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          FittedBox(
            child: Row(
              children: [
                for (final ch in code.split(''))
                  Container(
                    width: 40,
                    height: 50,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      ch,
                      style: const TextStyle(color: _violet, fontSize: 26, fontWeight: FontWeight.w900),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _violet),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Code $code copied — send it to a friend')),
              );
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copy code'),
          ),
          const SizedBox(height: 4),
          Text(
            'Friends add you with it in Profile → Friends',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// A friend (or request): picture with frame, name, streak, XP and signs.
class _FriendTile extends StatelessWidget {
  const _FriendTile({required this.friend, required this.trailing, this.onLongPress});

  final Friend friend;
  final Widget trailing;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = friend.profile;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
          child: Row(
            children: [
              UserAvatar(name: friend.name, url: p?.avatarUrl, frame: p?.frame, size: 46),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      friend.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                    if (p != null)
                      Text(
                        '🔥 ${p.streak} · ⭐ ${p.weekXp} XP this week · 📚 ${p.learned}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _InviteTile extends StatelessWidget {
  const _InviteTile({required this.invite, required this.onPlay, required this.onDismiss});

  final DuelInvite invite;
  final VoidCallback? onPlay;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final coop = invite.game == DuelGame.coop;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
      decoration: BoxDecoration(
        gradient: coop ? coopGradient : duelGradient,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          UserAvatar(name: invite.fromName, url: invite.fromAvatar, size: 42),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  coop ? '${invite.fromName} wants to team up!' : '${invite.fromName} challenged you!',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                ),
                Text(
                  '${invite.game.emoji} ${invite.game.title}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Not now',
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded, color: Colors.white70),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: duelPurple),
            onPressed: onPlay,
            child: const Text('Play', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }
}

/// Pick what to challenge a friend to: a duel game or co-op, and the signs.
class _ChallengeSheet extends StatefulWidget {
  const _ChallengeSheet({required this.friend});

  final Friend friend;

  @override
  State<_ChallengeSheet> createState() => _ChallengeSheetState();
}

class _ChallengeSheetState extends State<_ChallengeSheet> {
  DuelGame _game = DuelGame.quiz;
  SignMode _mode = SignMode.alphabet;

  /// Which sign kinds each game can use (others use letters or a mix).
  List<SignMode> get _modes => switch (_game) {
    DuelGame.quiz || DuelGame.memory => SignMode.values,
    DuelGame.coop => const [SignMode.alphabet, SignMode.number],
    _ => const [],
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final modes = _modes;
    if (!modes.contains(_mode) && modes.isNotEmpty) _mode = modes.first;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Challenge ${widget.friend.name}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final game in DuelGame.values)
                  ChoiceChip(
                    label: Text('${game.emoji} ${game.title}'),
                    selected: _game == game,
                    onSelected: (_) => setState(() => _game = game),
                  ),
              ],
            ),
            if (modes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in modes)
                    ChoiceChip(
                      label: Text(m.title),
                      selected: _mode == m,
                      onSelected: (_) => setState(() => _mode = m),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            GlowButton(
              label: _game == DuelGame.coop ? 'Team up & play first' : 'Challenge & play first',
              icon: Icons.bolt_rounded,
              colors: _game == DuelGame.coop ? const [coopBlue, coopTeal] : const [duelRed, duelPurple],
              onPressed: () => Navigator.of(context).pop((_game, _mode)),
            ),
          ],
        ),
      ),
    );
  }
}
