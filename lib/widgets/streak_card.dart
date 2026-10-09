import 'package:flutter/material.dart';

import '../services/app_settings.dart';
import '../services/user_data.dart';
import 'mascot.dart';

/// Daily streak: flame + count, a message, the last 7 days as dots and
/// today's XP towards the daily goal. Rebuild it inside a listener on [UserData].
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
                  frozen: data.isFrozenOn(d),
                  today: d.day == today.day && d.month == today.month,
                ),
            ],
          ),
          ListenableBuilder(
            listenable: AppSettings.instance,
            builder: (context, _) =>
                AppSettings.instance.dailyGoal > 0 ? const _DailyGoal() : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// "Daily goal 35 / 50 XP" with a bar; tap to change the goal.
class _DailyGoal extends StatelessWidget {
  const _DailyGoal();

  static const _gold = Color(0xFFEAB308);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = AppSettings.instance.dailyGoal;
    final xp = UserData.instance.xpToday;
    final done = UserData.instance.goalReachedToday || xp >= goal;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => showDailyGoalPicker(context),
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(done ? '⭐ Daily goal reached!' : '⭐ Daily goal', style: const TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('${xp.clamp(0, goal)} / $goal XP', style: theme.textTheme.bodySmall),
                Icon(Icons.chevron_right_rounded, size: 18, color: theme.colorScheme.onSurfaceVariant),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: done ? 1 : xp / goal,
                minHeight: 8,
                color: _gold,
                backgroundColor: _gold.withValues(alpha: 0.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet to pick the daily XP goal (or turn it off).
Future<void> showDailyGoalPicker(BuildContext context) async {
  final settings = AppSettings.instance;
  final picked = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .85,
    ),
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          Text('Daily goal', style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 4, 24, 8),
            child: Text('How much XP do you want to earn each day?', textAlign: TextAlign.center),
          ),
          for (final MapEntry(key: xp, value: name) in AppSettings.dailyGoals.entries)
            ListTile(
              title: Text(name),
              subtitle: Text('$xp XP a day'),
              trailing: settings.dailyGoal == xp ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(context, xp),
            ),
          ListTile(
            title: const Text('No goal'),
            trailing: settings.dailyGoal == 0 ? const Icon(Icons.check_rounded) : null,
            onTap: () => Navigator.pop(context, 0),
          ),
        ],
      ),
    ),
  );
  if (picked != null) settings.dailyGoal = picked;
}

class _Day extends StatelessWidget {
  const _Day({required this.letter, required this.active, required this.today, this.frozen = false});

  final String letter;
  final bool active;
  final bool today;

  /// Missed, but a streak freeze covered it.
  final bool frozen;

  static const _ice = Color(0xFF38BDF8);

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
            color: active
                ? flame
                : frozen
                ? _ice
                : scheme.surfaceContainerHighest,
            border: today ? Border.all(color: flame, width: 2) : null,
          ),
          child: active
              ? const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 20)
              : frozen
              ? const Icon(Icons.ac_unit_rounded, color: Colors.white, size: 18)
              : null,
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
