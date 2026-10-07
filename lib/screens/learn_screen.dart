import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../theme/learn_style.dart';
import '../widgets/sign_image.dart';
import '../widgets/streak_card.dart';
import 'bimo_says_screen.dart';
import 'duel_screen.dart';
import 'freeze_frame_screen.dart';
import 'leaderboard_screen.dart';
import 'lesson_screen.dart';
import 'memory_match_screen.dart';
import 'odd_one_out_screen.dart';
import 'quiz_screen.dart';
import 'sign_defender_screen.dart';
import 'sign_builder_screen.dart';
import 'sign_detail_screen.dart';
import 'sign_hangman_screen.dart';
import 'speed_run_screen.dart';
import 'topics_screen.dart';
import 'true_false_screen.dart';
import 'word_search_screen.dart';

/// Learning home: overall progress with a Continue button, a sign of the
/// day, colourful lesson tiles and the two quiz types.
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<Sign>>(
          future: SignRepository.instance.all(),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final all = snap.data!;
            return ListenableBuilder(
              listenable: UserData.instance,
              builder: (context, _) {
                final data = UserData.instance;
                final shad = ShadTheme.of(context);
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    _ProgressHero(all: all, learned: data.learnedCount(all)),
                    const SizedBox(height: 16),
                    const StreakCard(),
                    const SizedBox(height: 12),
                    if (data.learned.isNotEmpty) ...[_ReviewCard(all: all), const SizedBox(height: 12)],
                    const _LeaderboardCard(),
                    const SizedBox(height: 16),
                    if (all.isNotEmpty) _SignOfTheDay(sign: _signOfTheDay(all)),
                    const SizedBox(height: 24),
                    Text('Lessons', style: shad.textTheme.h4),
                    Text('Pick a category and learn sign by sign', style: shad.textTheme.muted),
                    const SizedBox(height: 12),
                    for (final mode in SignMode.values)
                      _LessonTile(mode: mode, signs: all.where((s) => s.mode == mode).toList()),
                    const SizedBox(height: 16),
                    Text('Test yourself', style: shad.textTheme.h4),
                    Text('Quick quizzes to check what you remember', style: shad.textTheme.muted),
                    const SizedBox(height: 12),
                    const IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _QuizCard(
                              emoji: '🖼️',
                              title: 'Picture quiz',
                              subtitle: 'See a sign, pick its meaning',
                              type: QuizType.picture,
                              colors: [Color(0xFFFACC15), Color(0xFFF97316)],
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: _QuizCard(
                              emoji: '📷',
                              title: 'Camera quiz',
                              subtitle: 'See a word, sign it',
                              type: QuizType.camera,
                              colors: [Color(0xFF3B82F6), Color(0xFF8B5CF6)],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('Games', style: shad.textTheme.h4),
                    Text('Play to practise · 📷 needs the camera', style: shad.textTheme.muted),
                    const SizedBox(height: 12),
                    _GameGrid(
                      tiles: [
                        _GameTile(
                          emoji: '🧠',
                          title: 'Memory Match',
                          subtitle: 'Pair each sign with its meaning',
                          colors: const [Color(0xFF14B8A6), Color(0xFF0EA5E9)],
                          open: () => const MemoryMatchScreen(),
                        ),
                        _GameTile(
                          emoji: '✅',
                          title: 'True or False',
                          subtitle: 'Does the sign match the word?',
                          colors: const [Color(0xFF0D9488), Color(0xFF4F46E5)],
                          best: data.trueFalseBest,
                          open: () => const TrueFalseScreen(),
                        ),
                        _GameTile(
                          emoji: '🧩',
                          title: 'Odd One Out',
                          subtitle: 'Spot the sign from another topic',
                          colors: const [Color(0xFFF59E0B), Color(0xFFF97316)],
                          best: data.oddOneOutBestScore,
                          open: () => const OddOneOutScreen(),
                        ),
                        _GameTile(
                          emoji: '🧱',
                          title: 'Sign Builder',
                          subtitle: 'Put signs in order to make a phrase',
                          colors: const [Color(0xFF10B981), Color(0xFF0D9488)],
                          best: data.signBuilderBestScore,
                          open: () => const SignBuilderScreen(),
                        ),
                        _GameTile(
                          emoji: '🔍',
                          title: 'Word Search',
                          subtitle: 'Watch the sign, find its word',
                          colors: const [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                          best: data.wordSearchBestScore,
                          open: () => const WordSearchScreen(),
                        ),
                        _GameTile(
                          emoji: '⚡',
                          title: 'Speed Run',
                          subtitle: 'Read and spell fingerspelling, fast',
                          colors: const [Color(0xFFEC4899), Color(0xFFF59E0B)],
                          badge: data.speedRunTopSpeed > 0
                              ? 'Best ${SpeedRunScreen.formatSpeed(data.speedRunTopSpeed / 10)}/s'
                              : null,
                          camera: true,
                          open: () => const SpeedRunScreen(),
                        ),
                        _GameTile(
                          emoji: '🚀',
                          title: 'Sign Defender',
                          subtitle: 'Sign the falling letters',
                          colors: const [Color(0xFF1E1B4B), Color(0xFF6D28D9)],
                          best: data.defenderBestScore,
                          camera: true,
                          open: () => const SignDefenderScreen(),
                        ),
                        _GameTile(
                          emoji: '🎈',
                          title: 'Sign Hangman',
                          subtitle: 'Fingerspell to guess the word',
                          colors: const [Color(0xFF38BDF8), Color(0xFFA78BFA)],
                          best: data.hangmanBestScore,
                          camera: true,
                          open: () => const SignHangmanScreen(),
                        ),
                        _GameTile(
                          emoji: '📸',
                          title: 'Freeze Frame',
                          subtitle: 'Sign the flashed sign from memory',
                          colors: const [Color(0xFF06B6D4), Color(0xFF2563EB)],
                          best: data.freezeFrameBestScore,
                          camera: true,
                          open: () => const FreezeFrameScreen(),
                        ),
                        _GameTile(
                          emoji: '👋',
                          title: 'Bimo Says',
                          subtitle: 'Copy Bimo\'s signs in order',
                          colors: const [Color(0xFF7C3AED), Color(0xFFDB2777), Color(0xFFF97316)],
                          best: data.bimoSaysBestAny,
                          camera: true,
                          open: () => const BimoSaysScreen(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const _DuelCard(),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  /// Same sign all day, a different one tomorrow.
  static Sign _signOfTheDay(List<Sign> all) {
    final now = DateTime.now();
    final day = DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    return all[day % all.length];
  }
}

/// Gradient card with a progress ring and "Continue" to the next unlearned sign.
class _ProgressHero extends StatelessWidget {
  const _ProgressHero({required this.all, required this.learned});

  final List<Sign> all;
  final int learned;

  @override
  Widget build(BuildContext context) {
    final next = all.where((s) => !UserData.instance.isLearned(s)).firstOrNull;
    final value = all.isEmpty ? 0.0 : learned / all.length;
    final done = next == null && all.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF14B8A6), Color(0xFF3B82F6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppTheme.radius + 6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      learned == 0
                          ? 'Selamat datang! 👋'
                          : done
                          ? 'Tahniah! 🎉'
                          : 'Teruskan! 💪',
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      learned == 0
                          ? 'Start your first BIM sign today'
                          : done
                          ? 'You learned every sign!'
                          : "You're doing great — keep going",
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 76,
                height: 76,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: value,
                      strokeWidth: 8,
                      strokeCap: StrokeCap.round,
                      color: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$learned',
                            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'of ${all.length}',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF0F172A)),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(learned == 0 ? 'Start learning' : 'Continue: ${next.label}'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => LessonScreen(mode: next.mode, startAt: next),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SignOfTheDay extends StatelessWidget {
  const _SignOfTheDay({required this.sign});

  final Sign sign;

  @override
  Widget build(BuildContext context) {
    final shad = ShadTheme.of(context);
    final style = LearnStyle.of(sign.mode);
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SignDetailScreen(sign: sign))),
      child: ShadCard(
        padding: const EdgeInsets.all(12),
        shadows: const [],
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SignImage(sign, width: 84, height: 84, fit: BoxFit.cover, decodeWidth: 84),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFACC15).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      '⭐ Sign of the day',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF854D0E)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(sign.label, style: shad.textTheme.h4.copyWith(color: style.color)),
                  Text('${sign.malay} · ${sign.english}', style: shad.textTheme.muted, maxLines: 1),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Listen',
              icon: Icon(Icons.volume_up_rounded, color: style.color),
              onPressed: () => Speech.instance.speak(sign.spoken),
            ),
          ],
        ),
      ),
    );
  }
}

/// Colourful lesson tile: category colour, a peek at its first signs and progress.
class _LessonTile extends StatelessWidget {
  const _LessonTile({required this.mode, required this.signs});

  final SignMode mode;
  final List<Sign> signs;

  @override
  Widget build(BuildContext context) {
    final style = LearnStyle.of(mode);
    final learned = UserData.instance.learnedCount(signs);
    final total = signs.length;
    final done = total > 0 && learned == total;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: style.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppTheme.radius + 4),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              // Words are split into topics (Time, People, ...); the rest open straight away.
              builder: (_) =>
                  mode == SignMode.word ? const TopicsScreen(mode: SignMode.word) : LessonScreen(mode: mode),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: style.color, borderRadius: BorderRadius.circular(16)),
                  alignment: Alignment.center,
                  child: Icon(style.icon, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(mode.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          if (done) ...[
                            const SizedBox(width: 6),
                            Icon(Icons.verified_rounded, size: 18, color: style.color),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text('$learned of $total signs', style: ShadTheme.of(context).textTheme.muted),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: total == 0 ? 0 : learned / total,
                          minHeight: 8,
                          color: style.color,
                          backgroundColor: style.color.withValues(alpha: 0.18),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _Peek(signs: signs.take(3).toList(), color: style.color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Up to three overlapping sign thumbnails.
class _Peek extends StatelessWidget {
  const _Peek({required this.signs, required this.color});

  final List<Sign> signs;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const size = 34.0;
    if (signs.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      width: size + (signs.length - 1) * 18,
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < signs.length; i++)
            Positioned(
              left: i * 18.0,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
                ),
                child: ClipOval(child: SignImage(signs[i], fit: BoxFit.cover, decodeWidth: size)),
              ),
            ),
        ],
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.colors,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final QuizType type;
  final List<Color> colors;

  Future<void> _start(BuildContext context) async {
    final modes = type == QuizType.picture ? <SignMode?>[null, ...SignMode.values] : SignMode.values;
    final mode = await showModalBottomSheet<(SignMode?,)>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Choose a category', style: Theme.of(context).textTheme.titleMedium),
            for (final m in modes)
              ListTile(
                leading: Text(m == null ? '🌟' : LearnStyle.of(m).emoji, style: const TextStyle(fontSize: 22)),
                title: Text(m?.title ?? 'All signs'),
                trailing: _BestScore(quizId: QuizScreen.quizId(type, m)),
                onTap: () => Navigator.pop(context, (m,)),
              ),
          ],
        ),
      ),
    );
    if (mode == null || !context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QuizScreen(type: type, mode: mode.$1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(AppTheme.radius + 4),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: InkWell(
          onTap: () => _start(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(emoji, style: const TextStyle(fontSize: 32)),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens [DuelScreen].
class _DuelCard extends StatelessWidget {
  const _DuelCard();

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(AppTheme.radius + 4),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFEF4444), Color(0xFFDB2777), Color(0xFF7C3AED)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DuelScreen())),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Text('⚔️', style: TextStyle(fontSize: 32)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Friend Duel',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Challenge a friend with a code',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Signs due in the review schedule; opens a review session.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.all});

  final List<Sign> all;

  @override
  Widget build(BuildContext context) {
    final data = UserData.instance;
    final due = data.dueForReview(all).length;
    final mastered = data.masteredCount(all);
    final masteredText = mastered > 0 ? ' · $mastered mastered' : '';
    if (due == 0) {
      final next = data.nextReview(all);
      final days = next?.difference(DateUtils.dateOnly(DateTime.now())).inDays;
      return ShadCard(
        padding: const EdgeInsets.all(16),
        shadows: const [],
        child: Row(
          children: [
            const Text('🧠', style: TextStyle(fontSize: 28)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Review: all caught up ✓', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    days == null
                        ? 'Signs you learn come back here to keep them fresh'
                        : 'Next review ${days == 1 ? 'tomorrow' : 'in $days days'}$masteredText',
                    style: ShadTheme.of(context).textTheme.muted,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Material(
      borderRadius: BorderRadius.circular(AppTheme.radius + 4),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0EA5E9), Color(0xFF14B8A6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: InkWell(
          onTap: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuizScreen(type: QuizType.review))),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Text('🧠', style: TextStyle(fontSize: 32)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$due sign${due == 1 ? '' : 's'} to review',
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Quick check before you forget them$masteredText',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Review',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two columns of [_GameTile]s, each row as tall as its tallest tile.
class _GameGrid extends StatelessWidget {
  const _GameGrid({required this.tiles});

  final List<_GameTile> tiles;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < tiles.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tiles[i]),
                  const SizedBox(width: 12),
                  Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox.shrink()),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A game in the grid: gradient, emoji, title, a line about it, and its
/// best score (or "Play"). Camera games get a 📷 badge.
class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.open,
    this.best = 0,
    this.badge,
    this.camera = false,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final Widget Function() open;

  /// Best score (0 = none yet), shown as "Best 120" unless [badge] is given.
  final int best;
  final String? badge;
  final bool camera;

  @override
  Widget build(BuildContext context) {
    final label = badge ?? (best > 0 ? 'Best $best' : null);
    return Material(
      borderRadius: BorderRadius.circular(AppTheme.radius + 6),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => open())),
          child: Stack(
            children: [
              // A soft bubble in the corner, like the game screens' heroes.
              Positioned(
                right: -26,
                top: -26,
                child: Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.12)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(emoji, style: const TextStyle(fontSize: 28)),
                        ),
                        const Spacer(),
                        if (camera)
                          Tooltip(
                            message: 'Uses the camera',
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text('📷', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      title,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                    ),
                    const Spacer(),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        label ?? 'Play ›',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// This week's XP, opens [LeaderboardScreen].
class _LeaderboardCard extends StatelessWidget {
  const _LeaderboardCard();

  @override
  Widget build(BuildContext context) {
    final data = UserData.instance;
    return Material(
      borderRadius: BorderRadius.circular(AppTheme.radius + 4),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LeaderboardScreen())),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Text('🏆', style: TextStyle(fontSize: 32)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Leaderboard',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Earn XP by learning and playing',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '⭐ ${data.weekXp} XP this week',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BestScore extends StatelessWidget {
  const _BestScore({required this.quizId});

  final String quizId;

  @override
  Widget build(BuildContext context) {
    final best = UserData.instance.bestScore(quizId);
    return Text(best == null ? '' : 'Best $best%', style: Theme.of(context).textTheme.labelLarge);
  }
}
