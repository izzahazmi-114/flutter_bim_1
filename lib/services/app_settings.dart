import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User preferences, saved on the device.
class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final AppSettings instance = AppSettings._();

  late SharedPreferences _prefs;

  Future<void> init(SharedPreferences prefs) async => _prefs = prefs;

  ThemeMode get themeMode => ThemeMode.values[_prefs.getInt('themeMode') ?? ThemeMode.system.index];
  set themeMode(ThemeMode v) => _set(() => _prefs.setInt('themeMode', v.index));

  /// Text-to-speech rate, 0.2 (slow) – 0.8 (fast).
  double get speechRate => _prefs.getDouble('speechRate') ?? 0.45;
  set speechRate(double v) => _set(() => _prefs.setDouble('speechRate', v));

  bool get frontCamera => _prefs.getBool('frontCamera') ?? true;
  set frontCamera(bool v) => _set(() => _prefs.setBool('frontCamera', v));

  /// Minimum model confidence before a prediction counts (higher = stricter).
  double get minConfidence => _prefs.getDouble('minConfidence') ?? 0.7;
  set minConfidence(double v) => _set(() => _prefs.setDouble('minConfidence', v));

  bool get soundEffects => _prefs.getBool('soundEffects') ?? true;
  set soundEffects(bool v) => _set(() => _prefs.setBool('soundEffects', v));

  /// Background music, and how loud (0–1). Kept soft by default, under the
  /// sound effects.
  bool get music => _prefs.getBool('music') ?? true;
  set music(bool v) => _set(() => _prefs.setBool('music', v));

  double get musicVolume => _prefs.getDouble('musicVolume') ?? 0.35;
  set musicVolume(double v) => _set(() => _prefs.setDouble('musicVolume', v));

  /// The first-launch tutorial has been seen (or skipped).
  bool get onboarded => _prefs.getBool('onboarded') ?? false;
  set onboarded(bool v) => _set(() => _prefs.setBool('onboarded', v));

  bool get saveHistory => _prefs.getBool('saveHistory') ?? true;
  set saveHistory(bool v) => _set(() => _prefs.setBool('saveHistory', v));

  /// XP to earn each day: 0 (off), or one of [dailyGoals].
  int get dailyGoal => _prefs.getInt('dailyGoal') ?? 30;
  set dailyGoal(int v) => _set(() => _prefs.setInt('dailyGoal', v));

  static const dailyGoals = {10: 'Casual', 30: 'Regular', 50: 'Serious', 100: 'Intense'};

  /// Daily practice reminder (see Reminders).
  bool get reminders => _prefs.getBool('reminders') ?? false;
  set reminders(bool v) => _set(() => _prefs.setBool('reminders', v));

  /// Reminder time of day, in minutes after midnight (default 7pm).
  int get reminderMinutes => _prefs.getInt('reminderMinutes') ?? 19 * 60;
  set reminderMinutes(int v) => _set(() => _prefs.setInt('reminderMinutes', v));

  TimeOfDay get reminderTime => TimeOfDay(hour: reminderMinutes ~/ 60, minute: reminderMinutes % 60);

  void _set(Future<bool> Function() write) {
    write();
    notifyListeners();
  }
}
