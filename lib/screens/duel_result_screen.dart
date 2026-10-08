import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sign.dart';
import '../services/account.dart';
import '../services/coop_sprint_game.dart';
import '../services/duel_service.dart';
import '../services/duel_watcher.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/confetti.dart';
import '../widgets/duel_widgets.dart';
import '../widgets/glow_button.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';
import 'duel_routes.dart';

/// Both players side by side with their scores, the winner, and every
/// question compared. While the friend hasn't played, shows the code to send.
class DuelResultScreen extends StatefulWidget {
  const DuelResultScreen({super.key, required this.duelId});

  final String duelId;

  @override
  State<DuelResultScreen> createState() => _DuelResultScreenState();
}

class _DuelResultScreenState extends State<DuelResultScreen> {
  late Future<(Duel, Map<String, Sign>)> _future = _load();

  Future<(Duel, Map<String, Sign>)> _load() async {
    final (duel, signs) = await (DuelService.fetch(widget.duelId), SignRepository.instance.all()).wait;
    // Seen it here, so no banner for it; also counts a win for the badges.
    DuelWatcher.instance.markSeen(duel);
    return (duel, {for (final s in signs) s.key: s});
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    await next.then((_) {}, onError: (_) {});
  }

  Future<void> _rematch(Duel duel, Map<String, Sign> signs) async {
    try {
      final next = await DuelService.start(duel.game, duel.mode);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => duelGameScreen(next)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Could not create a duel. Check your internet connection.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('⚔️ Duel result'),
        actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _refresh)],
      ),
      body: FutureBuilder<(Duel, Map<String, Sign>)>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Couldn't load the duel.\nCheck your internet connection.", textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _refresh, child: const Text('Try again')),
                ],
              ),
            );
          }
          final (duel, signs) = snap.data!;
          return _body(context, duel, signs);
        },
      ),
    );
  }

  Widget _body(BuildContext context, Duel duel, Map<String, Sign> signs) {
    if (duel.isCoop) return _coopBody(context, duel, signs);
    final theme = Theme.of(context);
    final me = duel.me;
    final them = duel.opponent;
    final outcome = duel.outcome;
    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
                decoration: BoxDecoration(gradient: duelGradient, borderRadius: BorderRadius.circular(28)),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: DuelSide(
                            name: me?.name ?? 'You',
                            // Always the current picture, even if this duel has an old one.
                            avatarUrl: Account.instance.avatarUrl,
                            score: me?.finished ?? false ? me!.score : null,
                            unit: duel.game.lowerWins ? 'moves' : 'points',
                            status: 'Not played',
                            winner: outcome == DuelOutcome.won,
                            isMe: true,
                          ),
                        ),
                        const VsBadge(),
                        Expanded(
                          child: DuelSide(
                            name: them?.name ?? '',
                            avatarUrl: them?.avatarUrl,
                            score: them?.finished ?? false ? them!.score : null,
                            unit: duel.game.lowerWins ? 'moves' : 'points',
                            status: them == null ? 'Not joined' : 'Playing…',
                            winner: outcome == DuelOutcome.lost,
                            empty: them == null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _OutcomeBanner(outcome: outcome, opponent: them?.name),
                  ],
                ),
              ),
              if (me?.finished ?? false) XpChip(_xp(duel, me!)),
              if (them == null) ...[const SizedBox(height: 14), _ShareCode(code: duel.code, joinable: duel.joinable)],
              if (them != null && !them.finished)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    '${them.name} hasn\'t finished yet. Pull down to refresh.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              const SizedBox(height: 18),
              if (duel.game != DuelGame.quiz) ...[
                Text('How you compare', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _StatsCompare(duel: duel),
              ] else ...[
                Text('Question by question', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
              ],
              if (duel.game == DuelGame.quiz)
                for (final (i, q) in duel.questions.indexed)
                  _QuestionRow(
                    index: i,
                    sign: signs[q.answer],
                    mine: me != null && i < me.answers.length ? me.answers[i] : null,
                    theirs: them != null && them.finished && i < them.answers.length ? them.answers[i] : null,
                    theirName: them?.name,
                  ),
              const SizedBox(height: 18),
              if (outcome != DuelOutcome.waiting)
                GlowButton(
                  label: 'Rematch',
                  icon: Icons.sports_kabaddi_rounded,
                  colors: const [duelRed, duelPurple],
                  onPressed: () => _rematch(duel, signs),
                ),
            ],
          ),
        ),
        if (outcome == DuelOutcome.won) const Positioned.fill(child: Confetti(pieces: 60)),
      ],
    );
  }
}

extension on _DuelResultScreenState {
  /// Co-op: the team side by side, the total against the goal, and each
  /// player's part.
  Widget _coopBody(BuildContext context, Duel duel, Map<String, Sign> signs) {
    final theme = Theme.of(context);
    final me = duel.me;
    final them = duel.opponent;
    final outcome = duel.outcome;
    final mine = me?.finished ?? false ? me!.score ?? 0 : 0;
    final theirs = them?.finished ?? false ? them!.score ?? 0 : 0;
    final total = mine + theirs;
    final reached = outcome == DuelOutcome.won;
    final banner = switch (outcome) {
      DuelOutcome.won => 'Goal reached! Team work 🎉',
      DuelOutcome.lost => 'So close — ${CoopSprint.goal - total} short. Again? 💪',
      _ when them == null => 'Waiting for a teammate to join…',
      _ when !(me?.finished ?? false) => 'Your turn!',
      _ => 'Waiting for ${them.name}…',
    };
    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
                decoration: BoxDecoration(gradient: coopGradient, borderRadius: BorderRadius.circular(28)),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: DuelSide(
                            name: me?.name ?? 'You',
                            avatarUrl: Account.instance.avatarUrl,
                            score: me?.finished ?? false ? mine : null,
                            unit: 'signs',
                            status: 'Not played',
                            winner: reached,
                            isMe: true,
                          ),
                        ),
                        const Text(
                          '+',
                          style: TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900),
                        ),
                        Expanded(
                          child: DuelSide(
                            name: them?.name ?? '',
                            avatarUrl: them?.avatarUrl,
                            score: them?.finished ?? false ? theirs : null,
                            unit: 'signs',
                            status: them == null ? 'Not joined' : 'Playing…',
                            winner: reached,
                            empty: them == null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Team $total / ${CoopSprint.goal}',
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 6),
                    TeamProgressBar(partner: theirs, mine: mine, goal: CoopSprint.goal, height: 18),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                      child: Text(
                        banner,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: coopBlue, fontSize: 17, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
              ),
              if (me?.finished ?? false) XpChip(UserData.coopXp(mine) + (reached ? UserData.coopBonusXp : 0)),
              if (them == null) ...[
                const SizedBox(height: 14),
                _ShareCode(code: duel.code, joinable: duel.joinable, teammate: true),
              ],
              if (them != null && !them.finished && (me?.finished ?? false))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    '${them.name} needs ${max(0, CoopSprint.goal - mine)} signs for the goal. Pull down to refresh.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              const SizedBox(height: 18),
              Text('Team play', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final (i, (label, emoji, key)) in const [('Signs', '✋', 'score'), ('Skips', '⏭', 'skips')].indexed)
                _CompareRow(
                  index: i,
                  label: label,
                  emoji: emoji,
                  mine: me?.finished ?? false ? '${key == 'score' ? mine : me!.stats['skips'] ?? 0}' : '…',
                  theirs: them?.finished ?? false ? '${key == 'score' ? theirs : them!.stats['skips'] ?? 0}' : '…',
                  theirName: them?.name ?? 'Teammate',
                  better: 0,
                ),
              const SizedBox(height: 18),
              if (outcome != DuelOutcome.waiting)
                GlowButton(
                  label: 'Team up again',
                  icon: Icons.groups_rounded,
                  colors: const [coopBlue, coopTeal],
                  onPressed: () => _rematch(duel, signs),
                ),
            ],
          ),
        ),
        if (reached) const Positioned.fill(child: Confetti(pieces: 60)),
      ],
    );
  }
}

/// XP the player got for this duel's game (same as playing it alone).
int _xp(Duel duel, DuelPlayer me) => switch (duel.game) {
  DuelGame.quiz => UserData.duelXp(me.correct ?? 0),
  DuelGame.memory => UserData.memoryXp(
    pairs: DuelService.memoryPairs,
    stars: UserData.memoryStars(pairs: DuelService.memoryPairs, moves: me.score ?? 999),
  ),
  DuelGame.speedrun => UserData.speedRunXp((me.stats['words'] as int?) ?? 0),
  DuelGame.truefalse => UserData.trueFalseXp((me.stats['correct'] as int?) ?? 0),
  DuelGame.coop => UserData.coopXp(me.score ?? 0),
};

/// Memory and Speed Run: each stat side by side; the better one is green.
class _StatsCompare extends StatelessWidget {
  const _StatsCompare({required this.duel});

  final Duel duel;

  static String _time(int? ms) => ms == null ? '–' : '${ms ~/ 60000}:${((ms ~/ 1000) % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final me = duel.me;
    final them = duel.opponent;
    final theirs = them != null && them.finished;
    // (label, emoji, my value, their value, lower is better, shown text)
    final rows = <(String, String, num?, num?, bool, String Function(num?))>[
      if (duel.game == DuelGame.memory) ...[
        ('Moves', '👆', me?.score, them?.score, true, (v) => v == null ? '–' : '$v'),
        (
          'Pairs found',
          '🔗',
          me?.stats['found'] as num?,
          them?.stats['found'] as num?,
          false,
          (v) => v == null ? '–' : '$v/${DuelService.memoryPairs}',
        ),
      ] else if (duel.game == DuelGame.truefalse) ...[
        ('Points', '⭐', me?.score, them?.score, false, (v) => v == null ? '–' : '$v'),
        (
          'Right',
          '✅',
          me?.stats['correct'] as num?,
          them?.stats['correct'] as num?,
          false,
          (v) => v == null ? '–' : '$v',
        ),
        (
          'Mistakes',
          '❌',
          me?.stats['wrong'] as num?,
          them?.stats['wrong'] as num?,
          true,
          (v) => v == null ? '–' : '$v',
        ),
        (
          'Best streak',
          '🔥',
          me?.stats['bestStreak'] as num?,
          them?.stats['bestStreak'] as num?,
          false,
          (v) => v == null ? '–' : '$v',
        ),
      ] else ...[
        ('Points', '⭐', me?.score, them?.score, false, (v) => v == null ? '–' : '$v'),
        (
          'Words read',
          '📖',
          me?.stats['words'] as num?,
          them?.stats['words'] as num?,
          false,
          (v) => v == null ? '–' : '$v/${DuelService.speedRunWords}',
        ),
        (
          'Top speed',
          '🏎️',
          me?.stats['topSpeed'] as num?,
          them?.stats['topSpeed'] as num?,
          false,
          (v) => v == null || v == 0 ? '–' : '${v / 10}/s',
        ),
      ],
      if (duel.game != DuelGame.truefalse) ('Time', '⏱', me?.timeMs, them?.timeMs, true, (v) => _time(v?.toInt())),
    ];
    return Column(
      children: [
        for (final (i, (label, emoji, mine, other, lowerBetter, text)) in rows.indexed)
          _CompareRow(
            index: i,
            label: label,
            emoji: emoji,
            mine: text(mine),
            theirs: theirs ? text(other) : '…',
            theirName: them?.name ?? 'Friend',
            // Who is better on this row, if both have played.
            better: !theirs || mine == null || other == null || mine == other
                ? 0
                : ((mine < other) == lowerBetter ? 1 : -1),
          ),
      ],
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({
    required this.index,
    required this.label,
    required this.emoji,
    required this.mine,
    required this.theirs,
    required this.theirName,
    required this.better,
  });

  final int index;
  final String label;
  final String emoji;
  final String mine;
  final String theirs;
  final String theirName;

  /// 1 = I'm better, -1 = they are, 0 = same or unknown.
  final int better;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget cell(String value, String who, bool wins) => Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: wins ? const Color(0xFF22C55E).withValues(alpha: 0.14) : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: wins ? const Color(0xFF16A34A) : null,
              ),
            ),
            Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
    final delay = 300 + 100 * index;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: delay + 350),
      curve: Interval(delay / (delay + 350), 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.colorScheme.outline),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 104,
              child: Row(
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(label, style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
            cell(mine, 'You', better == 1),
            const SizedBox(width: 6),
            cell(theirs, theirName, better == -1),
          ],
        ),
      ),
    );
  }
}

class _OutcomeBanner extends StatelessWidget {
  const _OutcomeBanner({required this.outcome, required this.opponent});

  final DuelOutcome outcome;
  final String? opponent;

  @override
  Widget build(BuildContext context) {
    final text = switch (outcome) {
      DuelOutcome.won => 'You won! 🎉',
      DuelOutcome.lost => '${opponent ?? 'Your friend'} won — rematch? 💪',
      DuelOutcome.draw => 'It\'s a draw! 🤝',
      DuelOutcome.waiting => opponent == null ? 'Waiting for a friend to join…' : 'Waiting for $opponent…',
    };
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.elasticOut,
      builder: (context, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: duelPurple, fontSize: 17, fontWeight: FontWeight.w900),
        ),
      ),
    );
  }
}

/// The duel code in big letter tiles, with a copy button.
class _ShareCode extends StatelessWidget {
  const _ShareCode({required this.code, required this.joinable, this.teammate = false});

  final String code;
  final bool joinable;

  /// Co-op: "teammate" rather than "friend".
  final bool teammate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!joinable) {
      return Text('Nobody joined this duel in time.', textAlign: TextAlign.center, style: theme.textTheme.bodyMedium);
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: duelPurple.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: duelPurple.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            teammate ? 'Send this code to your teammate' : 'Send this code to a friend',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (i, ch) in code.split('').indexed)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: Duration(milliseconds: 400 + 90 * i),
                  curve: Interval(90 * i / (400 + 90 * i), 1, curve: Curves.easeOutBack),
                  builder: (context, t, child) => Transform.scale(scale: t, child: child),
                  child: Container(
                    width: 42,
                    height: 52,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: duelGradient,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [BoxShadow(color: duelPurple.withValues(alpha: 0.3), blurRadius: 8)],
                    ),
                    child: Text(
                      ch,
                      style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: duelPurple),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('Code $code copied — paste it to your friend')));
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copy code'),
          ),
          const SizedBox(height: 4),
          Text(
            'They open Learn → Friend Duel → Join with a code',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// One question: the sign, its meaning, and how both players did.
class _QuestionRow extends StatelessWidget {
  const _QuestionRow({
    required this.index,
    required this.sign,
    required this.mine,
    required this.theirs,
    required this.theirName,
  });

  final int index;
  final Sign? sign;
  final DuelAnswer? mine;
  final DuelAnswer? theirs;
  final String? theirName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget mark(DuelAnswer? a, String who) {
      final Widget icon;
      if (a == null) {
        icon = Text('…', style: theme.textTheme.titleMedium);
      } else if (a.points > 0) {
        icon = Text(
          '+${a.points}',
          style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w900),
        );
      } else {
        icon = const Icon(Icons.close_rounded, color: duelRed, size: 20);
      }
      return SizedBox(
        width: 52,
        child: Column(
          children: [
            icon,
            Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Row(
        children: [
          SizedBox(width: 22, child: Text('${index + 1}', style: theme.textTheme.labelLarge)),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 44,
              height: 44,
              child: sign == null ? null : SignImage(sign!, fit: BoxFit.cover, decodeWidth: 44),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              sign == null ? '?' : duelMeaning(sign!),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          mark(mine, 'You'),
          mark(theirs, theirName ?? 'Friend'),
        ],
      ),
    );
  }
}
