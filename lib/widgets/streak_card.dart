import 'package:flutter/material.dart';

import '../services/user_data.dart';
import 'mascot.dart';

/// Daily streak: flame + count, a message, and the last 7 days as dots.
/// Rebuild it inside a listener on [UserData].
class StreakCard extends StatelessWidget {
  const StreakCard({super.key});

  static const _flame = Color(0xFFF97316);
  static const _days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = UserData.instance;
    final streak = data.streak;
    final today = DateTime.now();
    final week = [for (var i = 6; i >= 0; i--) DateTime(today.year, today.month, today.day - i)];

    final String message;
    if (data.activeToday) {
      message = streak > 1 ? 'Done for today — see you tomorrow! 🎉' : 'Great start! Come back tomorrow 🎉';
    } else if (streak > 0) {
      message = 'Learn something today to keep your streak!';
    } else {
      message = 'Learn a sign today to start a streak';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _flame.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _flame.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Faded flame until the user has been active today.
              Opacity(
                opacity: data.activeToday ? 1 : 0.35,
                child: const Text('🔥', style: TextStyle(fontSize: 34)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$streak day${streak == 1 ? '' : 's'} streak',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _flame),
                    ),
                    Text(message, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              if (data.bestStreak > 1)
                Column(
                  children: [
                    Text('${data.bestStreak}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Text('best', style: theme.textTheme.bodySmall),
                  ],
                ),
              const SizedBox(width: 8),
              Mascot(size: 64, mood: data.activeToday ? MascotMood.happy : MascotMood.sleepy),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final d in week)
                _Day(
                  letter: _days[d.weekday - 1],
                  active: data.isActiveOn(d),
                  today: d.day == today.day && d.month == today.month,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.letter, required this.active, required this.today});

  final String letter;
  final bool active;
  final bool today;

  @override
  Widget build(BuildContext context) {
    const flame = StreakCard._flame;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? flame : scheme.surfaceContainerHighest,
            border: today ? Border.all(color: flame, width: 2) : null,
          ),
          child: active ? const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 20) : null,
        ),
        const SizedBox(height: 4),
        Text(
          letter,
          style: TextStyle(
            fontSize: 11,
            fontWeight: today ? FontWeight.w800 : FontWeight.w500,
            color: today ? flame : scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
