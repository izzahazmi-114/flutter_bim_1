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
  late Map<String, int> _stats;
  late Set<String> _recognized;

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
    _stats = (jsonDecode(prefs.getString('stats') ?? '{}') as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v as int));
    _recognized = (prefs.getStringList('recognized') ?? []).toSet();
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
    _bumpStat('quizzes');
    if (percent == 100) _bumpStat('perfectQuizzes');
    final prev = _bestScores[quizId];
    if (prev != null && prev >= percent) return false;
    _bestScores[quizId] = percent;
    _prefs.setString('bestScores', jsonEncode(_bestScores));
    notifyListeners();
    return true;
  }

  // ---- Fingerspelling speed run --------------------------------------------
  /// Most words read in one run.
  int get speedRunBestWords => _bestScores['speedrun:words'] ?? 0;

  /// Fastest word read correctly, in tenths of a letter per second (35 = 3.5).
  int get speedRunTopSpeed => _bestScores['speedrun:speed'] ?? 0;

  /// Saves a finished run and returns true if it beat either record.
  bool recordSpeedRun({required int words, required int topSpeedTenths}) {
    recordActivity();
    var best = false;
    if (words > speedRunBestWords) {
      _bestScores['speedrun:words'] = words;
      best = true;
    }
    if (topSpeedTenths > speedRunTopSpeed) {
      _bestScores['speedrun:speed'] = topSpeedTenths;
      best = true;
    }
    if (best) _prefs.setString('bestScores', jsonEncode(_bestScores));
    _bumpStat('speedRuns');
    return best;
  }

  // ---- Spell it (fingerspelling to the camera) -----------------------------
  /// Most words spelled in one 60 s run.
  int get spellRunBestWords => _bestScores['spellrun:words'] ?? 0;

  /// Saves a finished run and returns true if it is a new best.
  bool recordSpellRun({required int words, required int letters}) {
    recordActivity();
    _bumpStat('spellRuns');
    if (words <= spellRunBestWords) return false;
    _bestScores['spellrun:words'] = words;
    _prefs.setString('bestScores', jsonEncode(_bestScores));
    notifyListeners();
    return true;
  }

  // ---- Lifetime stats (for badges) ----------------------------------------
  // Kept apart from [history], which is capped and can be cleared.

  /// A lifetime counter, e.g. 'recognitions', 'confidentRecognitions',
  /// 'quizzes', 'perfectQuizzes', 'nightOwl', 'earlyBird'.
  int stat(String name) => _stats[name] ?? 0;

  /// Keys of every sign the camera has ever recognised.
  Set<String> get recognized => Set.unmodifiable(_recognized);

  /// Learned signs (keys).
  Set<String> get learned => Set.unmodifiable(_learned);

  String? _lastRecognized;
  DateTime? _lastRecognizedAt;

  /// Counts a camera recognition, whether or not history is saved.
  void recordRecognition(Sign s, double confidence) {
    final now = DateTime.now();
    // Same rule as history: holding one sign counts once.
    if (_lastRecognized == s.key && now.difference(_lastRecognizedAt!).inSeconds < 10) return;
    _lastRecognized = s.key;
    _lastRecognizedAt = now;
    _bumpStat('recognitions', save: false);
    if (confidence >= 0.9) _bumpStat('confidentRecognitions', save: false);
    if (_recognized.add(s.key)) _prefs.setStringList('recognized', _recognized.toList());
    _saveStats();
  }

  void _bumpStat(String name, {bool save = true}) {
    _stats[name] = stat(name) + 1;
    if (save) _saveStats();
  }

  void _saveStats() {
    _prefs.setString('stats', jsonEncode(_stats));
    notifyListeners();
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
    final hour = DateTime.now().hour;
    if (hour >= 22 && stat('nightOwl') == 0) _bumpStat('nightOwl');
    if (hour < 7 && stat('earlyBird') == 0) _bumpStat('earlyBird');
    if (_activeDays.add(_dayKey(_today()))) {
      _prefs.setStringList('activeDays', _activeDays.toList());
      notifyListeners();
    }
  }

  List<DateTime> get _sortedActiveDays => _activeDays.map(DateTime.parse).toList()..sort();

  /// True if the user was active on a Saturday and the Sunday after it.
  bool get hadActiveWeekend => _sortedActiveDays.any(
      (d) => d.weekday == DateTime.saturday && isActiveOn(DateTime(d.year, d.month, d.day + 1)));

  /// True if the user ever came back after 7 or more days away.
  bool get cameBack {
    final days = _sortedActiveDays;
    for (var i = 1; i < days.length; i++) {
      if (days[i].difference(days[i - 1]).inDays > 7) return true;
    }
    return false;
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
    final days = _sortedActiveDays;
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
