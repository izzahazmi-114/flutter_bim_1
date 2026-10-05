import 'package:flutter/material.dart';

import '../services/user_data.dart';
import '../theme/learn_style.dart';
import 'sign.dart';
import 'sign_mode.dart';

/// A badge with one or more tiers. [targets] are the values needed for each
/// tier (e.g. 10 / 50 / 100 signs learned) and [value] is the user's current
/// progress. Named "Achievement" so it doesn't clash with Material's Badge.
@immutable
class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.emoji,
    required this.color,
    required this.describe,
    required this.targets,
    required this.value,
    this.hidden = false,
  });

  final String id;
  final String title;
  final String emoji;
  final Color color;

  /// What to do to reach a target, e.g. (50) => 'Learn 50 signs'.
  final String Function(int target) describe;
  final List<int> targets;
  final int value;

  /// Hidden badges show as "???" until unlocked.
  final bool hidden;

  /// Number of tiers reached by the current progress (0 = locked).
  int get level => targets.where((t) => value >= t).length;

  static const tierNames = ['Bronze', 'Silver', 'Gold', 'Diamond'];

  /// "Silver" for tiered badges, null for single-tier ones.
  String? tierName(int level) => targets.length > 1 && level > 0 ? tierNames[level - 1] : null;

  /// Every badge, with progress filled in from [data]. [signs] is the whole
  /// dictionary, needed for "learn all ..." badges and topic badges.
  static List<Achievement> all(UserData data, List<Sign> signs) {
    final learned = data.learned;
    int learnedWhere(bool Function(Sign) test) => signs.where((s) => test(s) && learned.contains(s.key)).length;
    int countWhere(bool Function(Sign) test) => signs.where(test).length;

    final letters = countWhere((s) => s.mode == SignMode.alphabet);
    final numbers = countWhere((s) => s.mode == SignMode.number);
    final words = countWhere((s) => s.mode == SignMode.word);
    final recognizableLetters = signs.where((s) => s.mode == SignMode.alphabet && s.recognizable).map((s) => s.key);

    final topics = <String, List<Sign>>{};
    for (final s in signs) {
      if ((s.topic?.trim() ?? '').isNotEmpty) topics.putIfAbsent(s.topicTitle, () => []).add(s);
    }

    return [
      // ---- Getting started
      Achievement(
        id: 'first_sign',
        title: 'First Sign',
        emoji: '👋',
        color: const Color(0xFF14B8A6),
        describe: (_) => 'Learn your first sign',
        targets: const [1],
        value: learned.length,
      ),
      Achievement(
        id: 'first_try',
        title: 'First Try',
        emoji: '📷',
        color: const Color(0xFF2563EB),
        describe: (_) => 'Get a sign recognised by the camera',
        targets: const [1],
        value: data.stat('recognitions'),
      ),
      Achievement(
        id: 'collector',
        title: 'Collector',
        emoji: '⭐',
        color: const Color(0xFFCA8A04),
        describe: (n) => 'Add $n signs to favorites',
        targets: const [5],
        value: data.favorites.length,
      ),
      Achievement(
        id: 'quiz_rookie',
        title: 'Quiz Rookie',
        emoji: '🎯',
        color: const Color(0xFFE11D48),
        describe: (_) => 'Finish your first quiz',
        targets: const [1],
        value: data.stat('quizzes'),
      ),

      // ---- Learning
      Achievement(
        id: 'learner',
        title: 'Sign Learner',
        emoji: '📚',
        color: const Color(0xFF6366F1),
        describe: (n) => 'Learn $n signs',
        targets: _upTo(const [10, 50, 100], signs.length),
        value: learned.length,
      ),
      if (letters > 0)
        Achievement(
          id: 'abc_master',
          title: 'ABC Master',
          emoji: '🔤',
          color: LearnStyle.alphabet.color,
          describe: (n) => 'Learn all $n letters',
          targets: [letters],
          value: learnedWhere((s) => s.mode == SignMode.alphabet),
        ),
      if (numbers > 0)
        Achievement(
          id: 'number_ninja',
          title: 'Number Ninja',
          emoji: '🔢',
          color: LearnStyle.number.color,
          describe: (n) => 'Learn all $n numbers',
          targets: [numbers],
          value: learnedWhere((s) => s.mode == SignMode.number),
        ),
      if (words > 0)
        Achievement(
          id: 'wordsmith',
          title: 'Wordsmith',
          emoji: '💬',
          color: LearnStyle.word.color,
          describe: (n) => 'Learn $n words',
          targets: _upTo(const [10, 25, 50], words),
          value: learnedWhere((s) => s.mode == SignMode.word),
        ),
      for (final MapEntry(key: topic, value: list) in topics.entries)
        Achievement(
          id: 'topic:${topic.toLowerCase()}',
          title: '$topic Pro',
          emoji: LearnStyle.topic(topic).emoji,
          color: LearnStyle.topic(topic).color,
          describe: (n) => 'Learn all $n "$topic" signs',
          targets: [list.length],
          value: list.where((s) => learned.contains(s.key)).length,
        ),

      // ---- Streaks
      Achievement(
        id: 'on_fire',
        title: 'On Fire',
        emoji: '🔥',
        color: const Color(0xFFF97316),
        describe: (n) => 'Reach a $n-day streak',
        targets: const [3, 7, 30, 100],
        value: data.bestStreak,
      ),
      Achievement(
        id: 'weekend',
        title: 'Weekend Warrior',
        emoji: '📅',
        color: const Color(0xFF0EA5E9),
        describe: (_) => 'Learn on a Saturday and the Sunday after',
        targets: const [1],
        value: data.hadActiveWeekend ? 1 : 0,
      ),
      Achievement(
        id: 'comeback',
        title: 'Comeback',
        emoji: '💪',
        color: const Color(0xFF10B981),
        describe: (_) => 'Come back after a week or more away',
        targets: const [1],
        value: data.cameBack ? 1 : 0,
        hidden: true,
      ),

      // ---- Camera
      Achievement(
        id: 'practice',
        title: 'Practice Makes Perfect',
        emoji: '🔁',
        color: const Color(0xFF2563EB),
        describe: (n) => 'Get $n signs recognised',
        targets: const [50, 200, 500],
        value: data.stat('recognitions'),
      ),
      Achievement(
        id: 'steady_hands',
        title: 'Steady Hands',
        emoji: '✋',
        color: const Color(0xFF8B5CF6),
        describe: (n) => 'Get $n signs recognised with 90%+ confidence',
        targets: const [10, 50, 200],
        value: data.stat('confidentRecognitions'),
      ),
      if (recognizableLetters.isNotEmpty)
        Achievement(
          id: 'spell_it_out',
          title: 'Spell It Out',
          emoji: '🔡',
          color: const Color(0xFFD946EF),
          describe: (n) => 'Get all $n letters recognised by the camera',
          targets: [recognizableLetters.length],
          value: recognizableLetters.where(data.recognized.contains).length,
        ),

      // ---- Quiz
      Achievement(
        id: 'perfect',
        title: 'Perfect Score',
        emoji: '💯',
        color: const Color(0xFFEF4444),
        describe: (n) => n == 1 ? 'Score 100% in a quiz' : 'Score 100% in $n quizzes',
        targets: const [1, 5, 20],
        value: data.stat('perfectQuizzes'),
      ),

      // ---- Speed run
      Achievement(
        id: 'quick_eyes',
        title: 'Quick Eyes',
        emoji: '⚡',
        color: const Color(0xFFF59E0B),
        describe: (n) => 'Read a fingerspelled word at $n letters/sec',
        targets: const [2, 3, 4, 5],
        value: data.speedRunTopSpeed ~/ 10,
      ),

      Achievement(
        id: 'fast_fingers',
        title: 'Fast Fingers',
        emoji: '🤟',
        color: const Color(0xFFEC4899),
        describe: (n) => 'Fingerspell $n words to the camera in one minute',
        targets: const [3, 6, 10],
        value: data.spellRunBestWords,
      ),

      // ---- Hidden
      Achievement(
        id: 'night_owl',
        title: 'Night Owl',
        emoji: '🦉',
        color: const Color(0xFF4F46E5),
        describe: (_) => 'Learn after 10pm',
        targets: const [1],
        value: data.stat('nightOwl'),
        hidden: true,
      ),
      Achievement(
        id: 'early_bird',
        title: 'Early Bird',
        emoji: '🐦',
        color: const Color(0xFFF59E0B),
        describe: (_) => 'Learn before 7am',
        targets: const [1],
        value: data.stat('earlyBird'),
        hidden: true,
      ),
    ];
  }

  /// Keeps the targets that are reachable with [total] signs; if none are,
  /// the only target is "all of them".
  static List<int> _upTo(List<int> targets, int total) {
    final reachable = targets.where((t) => t <= total).toList();
    if (reachable.isNotEmpty) return reachable;
    return [total > 0 ? total : targets.first];
  }
}
