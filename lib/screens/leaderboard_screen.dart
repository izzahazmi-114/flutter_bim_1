import 'package:flutter/material.dart';

import '../services/account.dart';
import '../services/duel_service.dart';
import '../services/leaderboard.dart';
import '../services/progress_sync.dart';
import '../services/user_data.dart';
import '../widgets/mascot.dart';
import '../widgets/user_avatar.dart';
import 'login_screen.dart';

/// Top players by XP, this week (resets every Monday) or of all time.
class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Leaderboard'),
          actions: [
            IconButton(
              icon: const Icon(Icons.info_outline),
              tooltip: 'How to earn XP',
              onPressed: () => showXpGuide(context),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'This week'),
              Tab(text: 'All time'),
            ],
          ),
        ),
        body: ListenableBuilder(
          listenable: Account.instance,
          // Keyed by user, so the boards reload after logging in.
          builder: (context, _) => TabBarView(
            key: ValueKey(Account.instance.user?.id),
            children: const [_Board(weekly: true), _Board(weekly: false)],
          ),
        ),
      ),
    );
  }
}

typedef _BoardData = ({List<LeaderboardEntry> top, int? myRank});

class _Board extends StatefulWidget {
  const _Board({required this.weekly});

  final bool weekly;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with AutomaticKeepAliveClientMixin {
  late Future<_BoardData> _future = _load();

  int get _myXp => widget.weekly ? UserData.instance.weekXp : UserData.instance.totalXp;

  Future<_BoardData> _load() async {
    // Send our latest XP first, so our own row is up to date.
    await ProgressSync.instance.flush();
    final top = await Leaderboard.top(weekly: widget.weekly);
    final signedIn = Account.instance.signedIn;
    final myRank = signedIn && _myXp > 0 ? await Leaderboard.rankOf(_myXp, weekly: widget.weekly) : null;
    return (top: top, myRank: myRank);
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    await next.catchError((_) => (top: <LeaderboardEntry>[], myRank: null));
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<_BoardData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) {
          return _Message(
            mood: MascotMood.oops,
            text: "Couldn't load the leaderboard.\nCheck your internet connection.",
            action: FilledButton(onPressed: _refresh, child: const Text('Try again')),
          );
        }
        final data = snap.data!;
        final myId = Account.instance.user?.id;
        final meListed = data.top.any((e) => e.userId == myId);
        return Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    _Intro(weekly: widget.weekly, xp: _myXp),
                    if (data.top.isEmpty)
                      _Message(
                        mood: MascotMood.sleepy,
                        text: widget.weekly
                            ? 'No one has earned XP this week yet.\nBe the first!'
                            : 'No one is on the leaderboard yet.\nBe the first!',
                      ),
                    if (data.top.isNotEmpty)
                      _Podium(
                        // New data after a refresh → play the entrance again.
                        key: ObjectKey(data.top),
                        places: [
                          for (final (i, e) in data.top.take(3).indexed)
                            (rank: _rankOf(data.top, i), entry: e, isMe: e.userId == myId),
                        ],
                      ),
                    for (final (i, e) in data.top.indexed.skip(3))
                      _SlideIn(
                        key: ObjectKey(e),
                        index: i - 3,
                        child: _Row(rank: _rankOf(data.top, i), entry: e, isMe: e.userId == myId),
                      ),
                  ],
                ),
              ),
            ),
            if (!Account.instance.signedIn)
              const _JoinBar()
            else if (!meListed && data.myRank != null)
              _MyRankBar(rank: data.myRank!, xp: _myXp),
          ],
        );
      },
    );
  }

  /// Players with the same XP share a rank (1, 2, 2, 4).
  static int _rankOf(List<LeaderboardEntry> top, int i) {
    while (i > 0 && top[i - 1].xp == top[i].xp) {
      i--;
    }
    return i + 1;
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.weekly, required this.xp});

  final bool weekly;
  final int xp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              weekly ? 'Your XP this week: $xp · resets every Monday' : 'Your total XP: $xp',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          TextButton(onPressed: () => showXpGuide(context), child: const Text('How to earn XP')),
        ],
      ),
    );
  }
}

typedef _Place = ({int rank, LeaderboardEntry entry, bool isMe});

/// Gold, silver and bronze for ranks 1–3: (light, dark).
(Color, Color) _medalColors(int rank) => switch (rank) {
  1 => (const Color(0xFFFDE68A), const Color(0xFFF59E0B)),
  2 => (const Color(0xFFF1F5F9), const Color(0xFF94A3B8)),
  _ => (const Color(0xFFFED7AA), const Color(0xFFC2410C)),
};

/// Top three on a podium: 2nd, 1st, 3rd from left to right. Empty spots
/// show a faded "?" until enough people have played.
///
/// Entrance: blocks rise 3rd → 2nd → 1st, each avatar pops in once its
/// block lands while its XP counts up, then the crown drops onto 1st place
/// and keeps floating. Plays again when the board reloads (new key).
class _Podium extends StatefulWidget {
  const _Podium({super.key, required this.places});

  /// Up to three places, best first.
  final List<_Place> places;

  @override
  State<_Podium> createState() => _PodiumState();
}

class _PodiumState extends State<_Podium> with TickerProviderStateMixin {
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));

  /// Crown float and 1st-place glow, looping after the entrance.
  late final _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_enter.isAnimating || _enter.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _enter.value = 1;
    } else {
      _enter.forward().then((_) {
        if (mounted) _idle.repeat(reverse: true);
      });
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _Place? at(int i) => i < widget.places.length ? widget.places[i] : null;
    Widget spot(int position) => Expanded(
      child: _PodiumSpot(place: at(position - 1), position: position, enter: _enter, idle: _idle),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 0),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [spot(2), const SizedBox(width: 6), spot(1), const SizedBox(width: 6), spot(3)],
      ),
    );
  }
}

class _PodiumSpot extends StatelessWidget {
  const _PodiumSpot({required this.place, required this.position, required this.enter, required this.idle});

  final _Place? place;

  /// 1, 2 or 3: sets the block height, avatar size and entrance order.
  final int position;
  final Animation<double> enter;
  final Animation<double> idle;

  @override
  Widget build(BuildContext context) {
    final place = this.place;
    final rank = place?.rank ?? position;
    final (light, dark) = _medalColors(rank);
    final first = position == 1;
    final avatar = first ? 76.0 : 60.0;
    final blockHeight = switch (position) {
      1 => 104.0,
      2 => 78.0,
      _ => 58.0,
    };

    // Timeline (fractions of the entrance): 3rd starts first, 1st last.
    final blockStart = (3 - position) * 0.12;
    final blockEnd = blockStart + 0.35;
    final block = CurvedAnimation(
      parent: enter,
      curve: Interval(blockStart, blockEnd, curve: Curves.easeOutBack),
    );
    final pop = CurvedAnimation(
      parent: enter,
      curve: Interval(blockEnd - 0.05, blockEnd + 0.3, curve: Curves.elasticOut),
    );
    final fade = CurvedAnimation(parent: enter, curve: Interval(blockEnd - 0.05, blockEnd + 0.15));
    final count = CurvedAnimation(
      parent: enter,
      curve: Interval(blockEnd, blockEnd + 0.35, curve: Curves.easeOut),
    );
    final crown = CurvedAnimation(
      parent: enter,
      curve: const Interval(0.82, 1, curve: Curves.bounceOut),
    );
    final float = CurvedAnimation(parent: idle, curve: Curves.easeInOut);

    return Opacity(
      opacity: place == null ? 0.45 : 1,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 26,
            child: first
                ? AnimatedBuilder(
                    animation: Listenable.merge([crown, float]),
                    builder: (context, child) => Opacity(
                      opacity: crown.value.clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, -30 * (1 - crown.value) - 3 * float.value),
                        child: Transform.rotate(angle: 0.12 * (float.value - 0.5), child: child),
                      ),
                    ),
                    child: const Text('👑', style: TextStyle(fontSize: 22)),
                  )
                : null,
          ),
          AnimatedBuilder(
            animation: Listenable.merge([pop, fade, float]),
            builder: (context, child) => Opacity(
              opacity: fade.value.clamp(0, 1),
              child: Transform.scale(scale: pop.value.clamp(0, 1.3), child: child),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                AnimatedBuilder(
                  animation: float,
                  builder: (context, child) => Container(
                    width: avatar,
                    height: avatar,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [light, dark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      // 1st place glows a little brighter and dimmer, like a light.
                      boxShadow: [
                        BoxShadow(
                          color: dark.withValues(alpha: first ? 0.45 + 0.25 * float.value : 0.5),
                          blurRadius: first ? 14 + 12 * float.value : 8,
                        ),
                      ],
                    ),
                    child: child,
                  ),
                  child: UserAvatar(
                    name: place?.entry.name ?? '',
                    url: place?.entry.avatarUrl,
                    frame: place?.entry.frame,
                    size: avatar - 6,
                    empty: place == null,
                  ),
                ),
                if (place?.isMe ?? false)
                  Positioned(
                    bottom: -8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                      child: const Text(
                        'YOU',
                        style: TextStyle(color: Color(0xFF6D28D9), fontSize: 10, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FadeTransition(
            opacity: fade,
            child: Text(
              place?.entry.name ?? '—',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: first ? 15 : 13),
            ),
          ),
          const SizedBox(height: 4),
          FadeTransition(
            opacity: fade,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(999),
              ),
              child: AnimatedBuilder(
                animation: count,
                builder: (context, _) => Text(
                  '${((place?.entry.xp ?? 0) * count.value).round()} XP',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Fixed height, so the podium doesn't change size while blocks rise.
          SizedBox(
            height: blockHeight,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: AnimatedBuilder(
                animation: block,
                builder: (context, child) => SizedBox(height: blockHeight * block.value.clamp(0, 1.15), child: child),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [light, dark],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                  ),
                  alignment: Alignment.topCenter,
                  padding: const EdgeInsets.only(top: 6),
                  child: FittedBox(
                    child: Text(
                      '$rank',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: first ? 40 : 30,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: dark, blurRadius: 6)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Slides a list row in from the right; later rows start a little later.
class _SlideIn extends StatelessWidget {
  const _SlideIn({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    const slide = 450;
    final delay = 500 + 90 * index.clamp(0, 8);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: delay + slide),
      curve: Interval(delay / (delay + slide), 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(48 * (1 - t), 0), child: child),
      ),
      child: child,
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.rank, required this.entry, required this.isMe});

  final int rank;
  final LeaderboardEntry entry;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Only reached by a tie with 3rd place.
    final medal = switch (rank) {
      1 => '🥇',
      2 => '🥈',
      3 => '🥉',
      _ => null,
    };
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isMe ? const Color(0xFF8B5CF6).withValues(alpha: 0.12) : scheme.surface,
        border: Border.all(color: isMe ? const Color(0xFF8B5CF6) : scheme.outline, width: isMe ? 1.5 : 1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: medal != null
                ? Text(medal, style: const TextStyle(fontSize: 22))
                : Text('$rank', style: theme.textTheme.titleMedium?.copyWith(color: scheme.onSurfaceVariant)),
          ),
          UserAvatar(name: entry.name, url: entry.avatarUrl, frame: entry.frame, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isMe ? '${entry.name} (you)' : entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: isMe ? FontWeight.w800 : FontWeight.w600),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '${entry.xp} XP',
              style: const TextStyle(color: Color(0xFF7C3AED), fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown when the player is ranked below the top [Leaderboard.size].
class _MyRankBar extends StatelessWidget {
  const _MyRankBar({required this.rank, required this.xp});

  final int rank;
  final int xp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.primary.withValues(alpha: 0.12),
      child: SafeArea(
        top: false,
        child: ListTile(
          leading: SizedBox(
            width: 36,
            child: Center(child: Text('#$rank', style: theme.textTheme.titleMedium)),
          ),
          title: Text('${Account.instance.name} (you)', style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: Text('$xp XP', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

class _JoinBar extends StatelessWidget {
  const _JoinBar();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: Row(
            children: [
              const Expanded(child: Text('Log in to join the leaderboard with your XP.')),
              FilledButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
                child: const Text('Log in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.mood, required this.text, this.action});

  final MascotMood mood;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Mascot(mood: mood, size: 110),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// Bottom sheet listing what gives XP (numbers come from [UserData]).
Future<void> showXpGuide(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('⭐ How to earn XP', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              const _XpRule(emoji: '👋', what: 'Practise on a new day', xp: '+${UserData.xpDailyVisit}'),
              const _XpRule(emoji: '📚', what: 'Learn a sign for the first time', xp: '+${UserData.xpLearnSign}'),
              _XpRule(
                emoji: '📝',
                what: 'Finish a quiz (more for a higher score)',
                xp: '+${UserData.quizXp(0)}–${UserData.quizXp(100)}',
              ),
              _XpRule(emoji: '⚡', what: 'Speed Run, per word read', xp: '+${UserData.speedRunXp(1)}'),
              _XpRule(emoji: '✋', what: 'Spell it, per word spelled', xp: '+${UserData.spellRunXp(1)}'),
              _XpRule(
                emoji: '🧠',
                what: 'Memory Match (more for fewer moves)',
                xp: '+${UserData.memoryXp(pairs: 6, stars: 1)}–${UserData.memoryXp(pairs: 10, stars: 3)}',
              ),
              _XpRule(emoji: '🚀', what: 'Sign Defender, per letter blasted', xp: '+${UserData.defenderXp(1)}'),
              _XpRule(emoji: '👋', what: 'Bimo Says, per round won', xp: '+${UserData.bimoSaysXp(1)}'),
              _XpRule(emoji: '✅', what: 'True or False, per right answer', xp: '+${UserData.trueFalseXp(1)}'),
              _XpRule(
                emoji: '⚔️',
                what: 'Friend Duel (more for right answers)',
                xp: '+${UserData.duelXp(0)}–${UserData.duelXp(DuelService.questionCount)}',
              ),
              const _XpRule(
                emoji: '📷',
                what: 'Sign recognised by the camera (up to ${UserData.maxRecognitionXpPerDay} a day)',
                xp: '+1',
              ),
              const SizedBox(height: 12),
              Text(
                'Signs you already learned don\'t give XP again, but quizzes and games can be '
                'replayed. The weekly board starts again every Monday.',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _XpRule extends StatelessWidget {
  const _XpRule({required this.emoji, required this.what, required this.xp});

  final String emoji;
  final String what;
  final String xp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(child: Text(what, style: theme.textTheme.bodyLarge)),
          const SizedBox(width: 8),
          Text(
            '$xp XP',
            style: theme.textTheme.titleSmall?.copyWith(color: const Color(0xFF7C3AED), fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
