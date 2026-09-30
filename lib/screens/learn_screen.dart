import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import 'lesson_screen.dart';
import 'quiz_screen.dart';

/// Lessons per category plus the two quiz types.
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  static const _icons = {
    SignMode.alphabet: Icons.abc_rounded,
    SignMode.number: Icons.pin_rounded,
    SignMode.word: Icons.chat_bubble_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = FeatureColors.of(context);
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
              final learned = data.learnedCount(all);
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  FeatureHeader(
                    title: 'Learn BIM',
                    subtitle: '$learned of ${all.length} signs learned',
                    icon: Icons.school_rounded,
                    color: colors.learn,
                    soft: colors.learnSoft,
                    child: LinearProgressIndicator(
                      value: all.isEmpty ? 0 : learned / all.length,
                      color: colors.learn,
                      backgroundColor: theme.colorScheme.surface,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Lessons', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  for (final mode in SignMode.values)
                    _LessonCard(
                      icon: _icons[mode]!,
                      mode: mode,
                      learned: data.learnedCount(all.where((s) => s.mode == mode)),
                      total: all.where((s) => s.mode == mode).length,
                    ),
                  const SizedBox(height: 24),
                  Text('Quiz', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  _QuizCard(
                    icon: Icons.image_rounded,
                    title: 'Picture quiz',
                    subtitle: 'See a sign, choose its meaning',
                    type: QuizType.picture,
                    color: colors.dictionary,
                    onColor: BimColors.navy,
                  ),
                  _QuizCard(
                    icon: Icons.videocam_rounded,
                    title: 'Camera quiz',
                    subtitle: 'See a word, sign it — the app checks you',
                    type: QuizType.camera,
                    color: colors.recognize,
                    onColor: Colors.white,
                  ),
                ],
              );
            },
          );
        },
        ),
      ),
    );
  }
}

/// Rounded square icon badge used on Learn cards.
class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.color, required this.onColor});

  final IconData icon;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) => Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: onColor),
      );
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({required this.icon, required this.mode, required this.learned, required this.total});

  final IconData icon;
  final SignMode mode;
  final int learned;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = FeatureColors.of(context);
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        leading: _IconBadge(icon: icon, color: colors.learn, onColor: Colors.white),
        title: Text(mode.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            LinearProgressIndicator(value: total == 0 ? 0 : learned / total, color: colors.learn),
            const SizedBox(height: 4),
            Text('$learned / $total learned'),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LessonScreen(mode: mode))),
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.color,
    required this.onColor,
  });

  final IconData icon;
  final Color color;
  final Color onColor;
  final String title;
  final String subtitle;
  final QuizType type;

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
                title: Text(m?.title ?? 'All signs'),
                trailing: _BestScore(quizId: QuizScreen.quizId(type, m)),
                onTap: () => Navigator.pop(context, (m,)),
              ),
          ],
        ),
      ),
    );
    if (mode == null || !context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuizScreen(type: type, mode: mode.$1)));
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        leading: _IconBadge(icon: icon, color: color, onColor: onColor),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _start(context),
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
