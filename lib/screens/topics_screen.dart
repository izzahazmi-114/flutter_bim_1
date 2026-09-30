import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../theme/learn_style.dart';
import '../widgets/sign_image.dart';
import 'lesson_screen.dart';

/// Topics of one category (e.g. Word → Time, People, Place), each opening a
/// lesson with just its signs.
class TopicsScreen extends StatelessWidget {
  const TopicsScreen({super.key, required this.mode});

  final SignMode mode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${mode.title} topics')),
      body: FutureBuilder<List<Sign>>(
        future: SignRepository.instance.byMode(mode),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final signs = snap.data!;
          final topics = <String, List<Sign>>{};
          for (final s in signs) {
            topics.putIfAbsent(s.topicTitle, () => []).add(s);
          }
          // Alphabetical, with the catch-all "Other" last.
          final names = topics.keys.toList()
            ..sort(
              (a, b) => a == 'Other'
                  ? 1
                  : b == 'Other'
                  ? -1
                  : a.compareTo(b),
            );
          return ListenableBuilder(
            listenable: UserData.instance,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _TopicCard(
                  mode: mode,
                  title: 'All ${mode.title.toLowerCase()}s',
                  signs: signs,
                  style: LearnStyle.of(mode),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.95,
                  children: [
                    for (final name in names)
                      _TopicCard(
                        mode: mode,
                        title: name,
                        topic: name,
                        signs: topics[name]!,
                        style: name == 'Other'
                            ? const LearnStyle(Color(0xFF64748B), Icons.more_horiz_rounded, '🧩')
                            : LearnStyle.topic(name),
                        compact: true,
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({
    required this.mode,
    required this.title,
    this.topic,
    required this.signs,
    required this.style,
    this.compact = false,
  });

  final SignMode mode;
  final String title;
  final String? topic;
  final List<Sign> signs;
  final LearnStyle style;

  /// Grid tile (topic) instead of the full-width "All" banner.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final learned = UserData.instance.learnedCount(signs);
    final progress = LinearProgressIndicator(
      value: signs.isEmpty ? 0 : learned / signs.length,
      minHeight: 6,
      borderRadius: BorderRadius.circular(6),
      color: style.color,
      backgroundColor: style.color.withValues(alpha: 0.18),
    );
    final badge = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(color: style.color, borderRadius: BorderRadius.circular(14)),
      alignment: Alignment.center,
      child: Icon(style.icon, color: Colors.white, size: 26),
    );
    final titleText = Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700), maxLines: 1);
    final count = Text('$learned / ${signs.length} learned', style: Theme.of(context).textTheme.bodySmall);
    return Material(
      color: style.color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(AppTheme.radius + 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => LessonScreen(mode: mode, topic: topic),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        badge,
                        if (signs.isNotEmpty) _Thumb(sign: signs.first),
                      ],
                    ),
                    const Spacer(),
                    titleText,
                    count,
                    const SizedBox(height: 8),
                    progress,
                  ],
                )
              : Row(
                  children: [
                    badge,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [titleText, count, const SizedBox(height: 8), progress],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.sign});

  final Sign sign;

  @override
  Widget build(BuildContext context) => ClipOval(child: SignImage(sign, width: 36, height: 36, fit: BoxFit.cover, decodeWidth: 36));
}
