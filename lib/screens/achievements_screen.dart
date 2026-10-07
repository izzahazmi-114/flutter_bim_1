import 'package:flutter/material.dart';

import '../models/achievement.dart';
import '../services/achievements.dart';
import '../widgets/mascot.dart';

/// All badges: unlocked ones in colour, locked ones greyed out with progress.
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = Achievements.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Badges')),
      body: ListenableBuilder(
        listenable: service,
        builder: (context, _) {
          final all = service.all;
          if (all.isEmpty) return const Center(child: CircularProgressIndicator());
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    '${service.unlockedCount} of ${all.length} unlocked',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(12),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 200,
                    mainAxisExtent: 196,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: all.length,
                  itemBuilder: (context, i) => AchievementTile(all[i], level: service.levelOf(all[i])),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Round emoji medal; grey when locked.
class AchievementMedal extends StatelessWidget {
  const AchievementMedal(this.achievement, {super.key, required this.level, this.size = 56});

  final Achievement achievement;
  final int level;
  final double size;

  static const tierColors = [Color(0xFFCD7F32), Color(0xFF94A3B8), Color(0xFFEAB308), Color(0xFF38BDF8)];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unlocked = level > 0;
    final tiered = achievement.targets.length > 1;
    final hiddenLocked = achievement.hidden && !unlocked;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: unlocked ? achievement.color.withValues(alpha: 0.15) : scheme.surfaceContainerHighest,
        border: Border.all(
          color: unlocked ? (tiered ? tierColors[level - 1] : achievement.color) : scheme.outlineVariant,
          width: size / 18,
        ),
      ),
      child: hiddenLocked
          ? Icon(Icons.question_mark_rounded, size: size * 0.45, color: scheme.onSurfaceVariant)
          : Opacity(
              opacity: unlocked ? 1 : 0.3,
              child: ColorFiltered(
                // Greyscale when locked.
                colorFilter: unlocked
                    ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                    : const ColorFilter.matrix([
                        0.33, 0.33, 0.33, 0, 0, //
                        0.33, 0.33, 0.33, 0, 0,
                        0.33, 0.33, 0.33, 0, 0,
                        0, 0, 0, 1, 0,
                      ]),
                child: Text(achievement.emoji, style: TextStyle(fontSize: size * 0.45)),
              ),
            ),
    );
  }
}

class AchievementTile extends StatelessWidget {
  const AchievementTile(this.achievement, {super.key, required this.level});

  final Achievement achievement;

  /// Highest tier reached (from [Achievements.levelOf]).
  final int level;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = achievement;
    final hiddenLocked = a.hidden && level == 0;
    final maxed = level == a.targets.length;
    final tier = a.tierName(level);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            AchievementMedal(a, level: level),
            const SizedBox(height: 8),
            Text(
              hiddenLocked ? 'Secret badge' : a.title,
              style: theme.textTheme.titleSmall,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (tier != null)
              Text(tier, style: theme.textTheme.labelSmall?.copyWith(color: AchievementMedal.tierColors[level - 1])),
            const SizedBox(height: 4),
            Expanded(
              child: Text(
                hiddenLocked
                    ? 'Keep learning to find it'
                    : maxed
                        ? a.describe(a.targets.last)
                        : a.describe(a.targets[level]),
                style: muted,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (maxed)
              Text('Complete ✓', style: theme.textTheme.labelMedium?.copyWith(color: a.color))
            else if (!hiddenLocked) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: (a.value / a.targets[level]).clamp(0, 1).toDouble(),
                  minHeight: 6,
                  color: a.color,
                  backgroundColor: a.color.withValues(alpha: 0.15),
                ),
              ),
              const SizedBox(height: 4),
              Text('${a.value.clamp(0, a.targets[level])}/${a.targets[level]}', style: muted),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Badge unlocked!" dialog.
Future<void> showAchievementUnlocked(BuildContext context, Achievement a, int level) {
  final tier = a.tierName(level);
  return showDialog<void>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      return AlertDialog(
        contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Badge unlocked! 🎉', style: theme.textTheme.titleMedium?.copyWith(color: a.color)),
            const SizedBox(height: 16),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Mascot(size: 110, mood: MascotMood.surprised, celebrateOnStart: true),
                  const SizedBox(width: 8),
                  AchievementMedal(a, level: level, size: 96),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(a.title, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
            if (tier != null)
              Text(tier, style: theme.textTheme.labelLarge?.copyWith(color: AchievementMedal.tierColors[level - 1])),
            const SizedBox(height: 6),
            Text(a.describe(a.targets[level - 1]), textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Awesome!')),
        ],
      );
    },
  );
}
