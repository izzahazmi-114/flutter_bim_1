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

  bool get saveHistory => _prefs.getBool('saveHistory') ?? true;
  set saveHistory(bool v) => _set(() => _prefs.setBool('saveHistory', v));

  void _set(Future<bool> Function() write) {
    write();
    notifyListeners();
  }
}
