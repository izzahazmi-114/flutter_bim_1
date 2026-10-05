import 'package:flutter/material.dart';

import '../models/sign_mode.dart';

/// Colour + icon for a lesson category or word topic, so each one is easy
/// to recognise at a glance.
@immutable
class LearnStyle {
  const LearnStyle(this.color, this.icon, [this.emoji = '']);

  final Color color;
  final IconData icon;
  final String emoji;

  static const alphabet = LearnStyle(Color(0xFF8B5CF6), Icons.abc_rounded, '🔤'); // violet
  static const number = LearnStyle(Color(0xFFF97316), Icons.pin_rounded, '🔢'); // orange
  static const word = LearnStyle(Color(0xFF14B8A6), Icons.chat_bubble_rounded, '💬'); // teal

  static LearnStyle of(SignMode mode) => switch (mode) {
        SignMode.alphabet => alphabet,
        SignMode.number => number,
        SignMode.word => word,
      };

  static const _topics = {
    'time': LearnStyle(Color(0xFF3B82F6), Icons.schedule_rounded, '⏰'),
    'masa': LearnStyle(Color(0xFF3B82F6), Icons.schedule_rounded, '⏰'),
    'people': LearnStyle(Color(0xFFEC4899), Icons.groups_rounded, '👥'),
    'orang': LearnStyle(Color(0xFFEC4899), Icons.groups_rounded, '👥'),
    'family': LearnStyle(Color(0xFFF43F5E), Icons.family_restroom_rounded, '👨‍👩‍👧'),
    'keluarga': LearnStyle(Color(0xFFF43F5E), Icons.family_restroom_rounded, '👨‍👩‍👧'),
    'talk': LearnStyle(Color(0xFF8B5CF6), Icons.forum_rounded, '🗣️'),
    'greeting': LearnStyle(Color(0xFF8B5CF6), Icons.waving_hand_rounded, '👋'),
    'greetings': LearnStyle(Color(0xFF8B5CF6), Icons.waving_hand_rounded, '👋'),
    'place': LearnStyle(Color(0xFF22C55E), Icons.place_rounded, '📍'),
    'tempat': LearnStyle(Color(0xFF22C55E), Icons.place_rounded, '📍'),
    'food': LearnStyle(Color(0xFFF59E0B), Icons.restaurant_rounded, '🍚'),
    'makanan': LearnStyle(Color(0xFFF59E0B), Icons.restaurant_rounded, '🍚'),
    'feeling': LearnStyle(Color(0xFFEF4444), Icons.favorite_rounded, '❤️'),
    'feelings': LearnStyle(Color(0xFFEF4444), Icons.favorite_rounded, '❤️'),
    'emotion': LearnStyle(Color(0xFFEF4444), Icons.favorite_rounded, '❤️'),
    'school': LearnStyle(Color(0xFF0EA5E9), Icons.school_rounded, '🏫'),
    'colour': LearnStyle(Color(0xFFD946EF), Icons.palette_rounded, '🎨'),
    'color': LearnStyle(Color(0xFFD946EF), Icons.palette_rounded, '🎨'),
    'animal': LearnStyle(Color(0xFF84CC16), Icons.pets_rounded, '🐾'),
    'transport': LearnStyle(Color(0xFF0EA5E9), Icons.directions_bus_rounded, '🚌'),
    'questions': LearnStyle(Color(0xFFF59E0B), Icons.help_rounded, '❓'),
    'weather': LearnStyle(Color(0xFF38BDF8), Icons.wb_cloudy_rounded, '🌦️'),
    'actions': LearnStyle(Color(0xFF14B8A6), Icons.directions_run_rounded, '🏃'),
    'describing': LearnStyle(Color(0xFFA855F7), Icons.auto_awesome_rounded, '✨'),
    'things': LearnStyle(Color(0xFF64748B), Icons.category_rounded, '📦'),
    'animals': LearnStyle(Color(0xFF84CC16), Icons.pets_rounded, '🐾'),
  };

  static const _fallback = [
    Color(0xFF6366F1),
    Color(0xFF06B6D4),
    Color(0xFFF97316),
    Color(0xFF10B981),
    Color(0xFFE11D48),
    Color(0xFFA855F7),
  ];

  /// Known topics get a matching icon; others a stable colour from the name.
  static LearnStyle topic(String name) =>
      _topics[name.toLowerCase()] ??
      LearnStyle(_fallback[name.codeUnits.fold(0, (a, b) => a + b) % _fallback.length], Icons.label_rounded, '✨');
}
