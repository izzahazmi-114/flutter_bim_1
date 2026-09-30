import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sign.dart';

class HistoryEntry {
  const HistoryEntry({required this.signKey, required this.confidence, required this.time});

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        signKey: j['sign'] as String,
        confidence: (j['conf'] as num).toDouble(),
        time: DateTime.fromMillisecondsSinceEpoch(j['t'] as int),
      );

  final String signKey;
  final double confidence;
  final DateTime time;

  Map<String, dynamic> toJson() => {'sign': signKey, 'conf': confidence, 't': time.millisecondsSinceEpoch};
}

/// Favorites, recognition history, learning progress and quiz scores.
/// Stored on the device for now; Phase C will sync this to Supabase.
class UserData extends ChangeNotifier {
  UserData._();

  static final UserData instance = UserData._();

  static const maxHistory = 200;

  late SharedPreferences _prefs;
  late Set<String> _favorites;
  late Set<String> _learned;
  late List<HistoryEntry> _history;
  late Map<String, int> _bestScores;
  late Set<String> _activeDays;

  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    _favorites = (prefs.getStringList('favorites') ?? []).toSet();
    _learned = (prefs.getStringList('learned') ?? []).toSet();
    _history = (prefs.getStringList('history') ?? [])
        .map((s) => HistoryEntry.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList();
    _bestScores = (jsonDecode(prefs.getString('bestScores') ?? '{}') as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v as int));
    _activeDays = (prefs.getStringList('activeDays') ?? []).toSet();
  }

  // ---- Favorites -----------------------------------------------------------
  Set<String> get favorites => Set.unmodifiable(_favorites);

  bool isFavorite(Sign s) => _favorites.contains(s.key);

  void toggleFavorite(Sign s) {
    if (!_favorites.remove(s.key)) _favorites.add(s.key);
    _prefs.setStringList('favorites', _favorites.toList());
    notifyListeners();
  }

  // ---- Learning progress ---------------------------------------------------
  bool isLearned(Sign s) => _learned.contains(s.key);

  int learnedCount(Iterable<Sign> signs) => signs.where(isLearned).length;

  void markLearned(Sign s) {
    recordActivity();
    if (_learned.add(s.key)) {
      _prefs.setStringList('learned', _learned.toList());
      notifyListeners();
    }
  }

  // ---- History -------------------------------------------------------------
  /// Newest first.
  List<HistoryEntry> get history => List.unmodifiable(_history);

  void addHistory(Sign s, double confidence) {
    final now = DateTime.now();
    // Holding the same sign should not create a new entry every few frames.
    if (_history.isNotEmpty) {
      final last = _history.first;
      if (last.signKey == s.key && now.difference(last.time).inSeconds < 10) return;
    }
    _history.insert(0, HistoryEntry(signKey: s.key, confidence: confidence, time: now));
    if (_history.length > maxHistory) _history.removeRange(maxHistory, _history.length);
    _saveHistory();
  }

  void removeHistory(HistoryEntry e) {
    _history.remove(e);
    _saveHistory();
  }

  void clearHistory() {
    _history.clear();
    _saveHistory();
  }

  void _saveHistory() {
    _prefs.setStringList('history', _history.map((e) => jsonEncode(e.toJson())).toList());
    notifyListeners();
  }

  // ---- Quiz ----------------------------------------------------------------
  /// Best score (percent) per quiz id, e.g. "picture:alphabet".
  int? bestScore(String quizId) => _bestScores[quizId];

  /// Saves the score and returns true if it is a new best.
  bool recordScore(String quizId, int percent) {
    recordActivity();
    final prev = _bestScores[quizId];
    if (prev != null && prev >= percent) return false;
    _bestScores[quizId] = percent;
    _prefs.setString('bestScores', jsonEncode(_bestScores));
    notifyListeners();
    return true;
  }

  // ---- Streak --------------------------------------------------------------
  // A day counts when the user learns: opens a lesson, practises, gets a sign
  // recognised or finishes a quiz. Stored as local dates ("2026-09-30").

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  bool isActiveOn(DateTime day) => _activeDays.contains(_dayKey(day));

  bool get activeToday => isActiveOn(_today());

  /// Marks today as active (cheap to call often; saves once per day).
  void recordActivity() {
    if (_activeDays.add(_dayKey(_today()))) {
      _prefs.setStringList('activeDays', _activeDays.toList());
      notifyListeners();
    }
  }

  /// Consecutive active days up to today. Still counts until the end of
  /// today if the user was active yesterday but not yet today.
  int get streak {
    var day = _today();
    if (!isActiveOn(day)) day = day.subtract(const Duration(days: 1));
    var count = 0;
    while (isActiveOn(day)) {
      count++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return count;
  }

  /// Longest run of consecutive active days ever.
  int get bestStreak {
    final days = _activeDays.map(DateTime.parse).toList()..sort();
    var best = 0, run = 0;
    DateTime? prev;
    for (final d in days) {
      run = prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }
}
