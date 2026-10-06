import 'dart:convert';
import 'dart:math';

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
/// Stored on the device; ProgressSync copies it to the user's account.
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
  late Map<String, int> _xpDays;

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
    _xpDays = (jsonDecode(prefs.getString('xpDays') ?? '{}') as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v as int));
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
      _addXp(xpLearnSign, save: false);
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
    _addXp(quizXp(percent));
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
    _addXp(speedRunXp(words));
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
    _addXp(spellRunXp(words));
    _bumpStat('spellRuns');
    if (words <= spellRunBestWords) return false;
    _bestScores['spellrun:words'] = words;
    _prefs.setString('bestScores', jsonEncode(_bestScores));
    notifyListeners();
    return true;
  }

  // ---- Memory Match ----------------------------------------------------------
  /// Stars for a finished board: 3 for few wrong flips, 1 for many.
  /// A perfect memory needs one move per pair.
  static int memoryStars({required int pairs, required int moves}) => moves <= pairs * 1.6
      ? 3
      : moves <= pairs * 2.4
      ? 2
      : 1;

  /// One per pair plus 3 per star: 9–15 on the smallest board.
  static int memoryXp({required int pairs, required int stars}) => pairs + 3 * stars;

  /// Best stars (0 = never finished) for a board id, e.g. "alphabet:6".
  int memoryBestStars(String boardId) => _bestScores['memory:$boardId'] ?? 0;

  /// Saves a finished board and returns true if it earned more stars than before.
  bool recordMemory(String boardId, {required int pairs, required int moves}) {
    recordActivity();
    final stars = memoryStars(pairs: pairs, moves: moves);
    _addXp(memoryXp(pairs: pairs, stars: stars), save: false);
    _bumpStat('memoryGames', save: false);
    final best = stars > memoryBestStars(boardId);
    if (best) {
      _bestScores['memory:$boardId'] = stars;
      _prefs.setString('bestScores', jsonEncode(_bestScores));
    }
    _saveStats();
    return best;
  }

  // ---- Sign Defender -------------------------------------------------------
  /// 2 XP per letter blasted.
  static int defenderXp(int letters) => 2 * letters;

  int get defenderBestScore => _bestScores['defender:score'] ?? 0;

  /// Saves a finished game and returns true if it is a new best score.
  bool recordDefender({required int score, required int letters}) {
    recordActivity();
    _addXp(defenderXp(letters), save: false);
    _bumpStat('defenderGames', save: false);
    _stats['defenderLetters'] = stat('defenderLetters') + letters;
    final best = score > defenderBestScore;
    if (best) {
      _bestScores['defender:score'] = score;
      _prefs.setString('bestScores', jsonEncode(_bestScores));
    }
    _saveStats();
    return best;
  }

  // ---- Bimo Says -------------------------------------------------------------
  /// 3 XP per round won.
  static int bimoSaysXp(int rounds) => 3 * rounds;

  /// Longest sequence ever signed back, per sign type ("alphabet", "number").
  int bimoSaysBest(String mode) => _bestScores['bimosays:$mode'] ?? 0;

  /// Longest sequence in either sign type.
  int get bimoSaysBestAny => max(bimoSaysBest('alphabet'), bimoSaysBest('number'));

  /// Saves a finished game and returns true if it is a new longest sequence.
  bool recordBimoSays(String mode, {required int longest, required int rounds}) {
    recordActivity();
    _addXp(bimoSaysXp(rounds), save: false);
    _bumpStat('bimoSaysGames', save: false);
    final best = longest > bimoSaysBest(mode);
    if (best) {
      _bestScores['bimosays:$mode'] = longest;
      _prefs.setString('bestScores', jsonEncode(_bestScores));
    }
    _saveStats();
    return best;
  }

  // ---- Friend Duel -----------------------------------------------------------
  /// 5 for finishing, plus 1 per right answer.
  static int duelXp(int correct) => 5 + correct;

  void recordDuel({required int correct}) {
    _addXp(duelXp(correct), save: false);
    countDuelPlayed();
  }

  /// Any duel game finished and saved.
  void countDuelPlayed() {
    recordActivity();
    _bumpStat('duels');
  }

  /// Counts a duel's final result once (for the "Champion" badge). Duels
  /// already counted on this phone are remembered, so it's counted once.
  void recordDuelResult(String duelId, {required bool won}) {
    final counted = (_prefs.getStringList('countedDuels') ?? []).toSet();
    if (!counted.add(duelId)) return;
    _prefs.setStringList('countedDuels', counted.toList());
    if (won) _bumpStat('duelsWon');
  }

  // ---- True or False ---------------------------------------------------------
  /// 1 XP per right answer.
  static int trueFalseXp(int correct) => correct;

  int get trueFalseBest => _bestScores['truefalse:score'] ?? 0;

  /// Most right answers in one round.
  int get trueFalseBestCorrect => _bestScores['truefalse:correct'] ?? 0;

  /// Saves a finished round and returns true if it is a new best score.
  bool recordTrueFalse({required int score, required int correct}) {
    recordActivity();
    _addXp(trueFalseXp(correct), save: false);
    _bumpStat('trueFalseGames', save: false);
    if (correct > trueFalseBestCorrect) _bestScores['truefalse:correct'] = correct;
    final best = score > trueFalseBest;
    if (best) _bestScores['truefalse:score'] = score;
    _prefs.setString('bestScores', jsonEncode(_bestScores));
    _saveStats();
    return best;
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
    final day = _dayKey(_today());
    if (_recognitionXpDay != day) {
      _recognitionXpDay = day;
      _recognitionXpToday = 0;
    }
    if (_recognitionXpToday < maxRecognitionXpPerDay) {
      _recognitionXpToday++;
      _addXp(1, save: false);
    }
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

  // ---- XP (for levels and the leaderboard) ---------------------------------
  // Saved per local day ("2026-10-06": 45), so the week's XP can be summed.

  static const xpLearnSign = 10;
  static const xpDailyVisit = 5;
  static const maxRecognitionXpPerDay = 30;

  /// 5 for finishing, plus 1 per 10%: 5–15.
  static int quizXp(int percent) => 5 + percent ~/ 10;
  static int speedRunXp(int words) => 2 * words;
  static int spellRunXp(int words) => 3 * words;

  /// Camera recognitions give 1 XP each, up to [maxRecognitionXpPerDay].
  /// Counted per app session, so holding signs to the camera can't farm XP.
  int _recognitionXpToday = 0;
  String? _recognitionXpDay;

  int get totalXp => _xpDays.values.fold(0, (a, b) => a + b);

  int get xpToday => _xpDays[_dayKey(_today())] ?? 0;

  /// XP since Monday.
  int get weekXp {
    final start = weekStartKey;
    return _xpDays.entries.where((e) => e.key.compareTo(start) >= 0).fold(0, (a, e) => a + e.value);
  }

  /// This week's Monday ("2026-10-05"); the leaderboard resets then.
  static String get weekStartKey {
    final t = _today();
    return _dayKey(DateTime(t.year, t.month, t.day - (t.weekday - DateTime.monday)));
  }

  void _addXp(int xp, {bool save = true}) {
    if (xp <= 0) return;
    final day = _dayKey(_today());
    _xpDays[day] = (_xpDays[day] ?? 0) + xp;
    _prefs.setString('xpDays', jsonEncode(_xpDays));
    if (save) notifyListeners();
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
      _addXp(xpDailyVisit, save: false);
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

  // ---- Account sync ----------------------------------------------------------
  // The whole state as JSON, stored in public.user_progress.data.

  Map<String, dynamic> toJson() => {
    'favorites': _favorites.toList(),
    'learned': _learned.toList(),
    'history': _history.map((e) => e.toJson()).toList(),
    'bestScores': _bestScores,
    'activeDays': _activeDays.toList(),
    'stats': _stats,
    'recognized': _recognized.toList(),
    'xpDays': _xpDays,
  };

  /// Combines [json] with what is on the phone, keeping the most of both:
  /// sets are joined, scores and counters keep the higher value.
  void merge(Map<String, dynamic> json) {
    Set<String> strings(String k) => ((json[k] as List?) ?? const []).cast<String>().toSet();
    Map<String, int> ints(String k) =>
        ((json[k] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, (v as num).toInt()));
    void keepMax(Map<String, int> into, Map<String, int> from) =>
        from.forEach((k, v) => into[k] = max(v, into[k] ?? v));

    _favorites.addAll(strings('favorites'));
    _learned.addAll(strings('learned'));
    _activeDays.addAll(strings('activeDays'));
    _recognized.addAll(strings('recognized'));
    keepMax(_bestScores, ints('bestScores'));
    keepMax(_stats, ints('stats'));
    keepMax(_xpDays, ints('xpDays'));

    final seen = {for (final e in _history) '${e.signKey}@${e.time.millisecondsSinceEpoch}'};
    for (final j in (json['history'] as List?) ?? const []) {
      final e = HistoryEntry.fromJson(j as Map<String, dynamic>);
      if (seen.add('${e.signKey}@${e.time.millisecondsSinceEpoch}')) _history.add(e);
    }
    _history.sort((a, b) => b.time.compareTo(a.time));
    if (_history.length > maxHistory) _history.removeRange(maxHistory, _history.length);
    _saveAll();
  }

  /// Forgets everything on this phone (after logging out).
  void clear() {
    _favorites.clear();
    _learned.clear();
    _history.clear();
    _bestScores.clear();
    _activeDays.clear();
    _stats.clear();
    _recognized.clear();
    _xpDays.clear();
    _prefs.remove('countedDuels');
    _saveAll();
  }

  void _saveAll() {
    _prefs
      ..setStringList('favorites', _favorites.toList())
      ..setStringList('learned', _learned.toList())
      ..setStringList('history', _history.map((e) => jsonEncode(e.toJson())).toList())
      ..setString('bestScores', jsonEncode(_bestScores))
      ..setStringList('activeDays', _activeDays.toList())
      ..setString('stats', jsonEncode(_stats))
      ..setStringList('recognized', _recognized.toList())
      ..setString('xpDays', jsonEncode(_xpDays));
    notifyListeners();
  }
}
