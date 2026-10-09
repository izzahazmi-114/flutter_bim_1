import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/learning_path.dart';
import '../models/bimo_sticker.dart';
import '../models/bimo_effect.dart';
import '../models/shop_item.dart';
import '../models/sign.dart';
import 'app_settings.dart';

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

/// Where a sign is in the review schedule (see [UserData.recordAnswer]).
class ReviewState {
  const ReviewState({required this.box, required this.due, required this.time});

  factory ReviewState.fromJson(Map<String, dynamic> j) =>
      ReviewState(box: (j['b'] as num).toInt(), due: j['d'] as String, time: (j['t'] as num).toInt());

  /// 0 = just missed, up to [UserData.reviewDays].length - 1 = well known.
  final int box;

  /// Local day it should be reviewed ("2026-10-08").
  final String due;

  /// When it was last answered (ms), so the newest wins when syncing.
  final int time;

  Map<String, dynamic> toJson() => {'b': box, 'd': due, 't': time};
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
  late Map<String, ReviewState> _reviews;
  late Set<String> _goalDays;
  late Set<String> _owned;
  late Map<String, String> _equipped;
  late Set<String> _frozenDays;
  late Set<String> _checkpoints;

  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    _favorites = (prefs.getStringList('favorites') ?? []).toSet();
    _learned = (prefs.getStringList('learned') ?? []).toSet();
    _history = (prefs.getStringList('history') ?? [])
        .map((s) => HistoryEntry.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList();
    _bestScores = (jsonDecode(prefs.getString('bestScores') ?? '{}') as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, v as int),
    );
    _activeDays = (prefs.getStringList('activeDays') ?? []).toSet();
    _stats = (jsonDecode(prefs.getString('stats') ?? '{}') as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, v as int),
    );
    _recognized = (prefs.getStringList('recognized') ?? []).toSet();
    _xpDays = (jsonDecode(prefs.getString('xpDays') ?? '{}') as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, v as int),
    );
    _reviews = (jsonDecode(prefs.getString('reviews') ?? '{}') as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, ReviewState.fromJson(v as Map<String, dynamic>)),
    );
    _goalDays = (prefs.getStringList('goalDays') ?? []).toSet();
    _owned = (prefs.getStringList('owned') ?? []).toSet();
    _equipped = (jsonDecode(prefs.getString('equipped') ?? '{}') as Map<String, dynamic>).cast<String, String>();
    _migrateOutfit();
    _equipped.remove('theme');
    _prefs.setString('equipped', jsonEncode(_equipped));
    _frozenDays = (prefs.getStringList('frozenDays') ?? []).toSet();
    _checkpoints = (prefs.getStringList('checkpoints') ?? []).toSet();
    _scheduleUnreviewed();
    _showWorn();
    _useFreezes();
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
      // First review tomorrow, as if answered right once.
      if (!_reviews.containsKey(s.key)) _setReview(s.key, 1);
      notifyListeners();
    }
  }

  /// Signs the user already knows (from the placement quiz): learned, but
  /// without XP, so skipping ahead doesn't climb the leaderboard. Reviews
  /// start a few days out.
  void markKnown(Iterable<Sign> signs) {
    var changed = false;
    for (final s in signs) {
      if (!_learned.add(s.key)) continue;
      changed = true;
      if (!_reviews.containsKey(s.key)) _setReview(s.key, 2);
    }
    if (!changed) return;
    _prefs.setStringList('learned', _learned.toList());
    notifyListeners();
  }

  // ---- Learning path ----------------------------------------------------------

  static const checkpointXp = 20;

  /// Score needed to pass a checkpoint quiz.
  static const checkpointPass = 80;

  bool passedCheckpoint(String id) => _checkpoints.contains(id);

  int get checkpointsPassed => _checkpoints.length;

  /// Marks a checkpoint passed ([xp]: give the bonus). Returns false if it
  /// already was.
  bool passCheckpoint(String id, {bool xp = true}) {
    if (!_checkpoints.add(id)) return false;
    _prefs.setStringList('checkpoints', _checkpoints.toList());
    if (xp) {
      recordActivity();
      _addXp(checkpointXp, save: false);
    }
    notifyListeners();
    return true;
  }

  /// A lesson is done when all its signs are learned; a checkpoint when
  /// passed (or, if none of its signs has a picture to quiz on, when they're
  /// all learned).
  bool isStepDone(PathStep step) {
    if (!step.isCheckpoint) return step.signs.every(isLearned);
    return passedCheckpoint(step.id) || (!step.signs.any((s) => s.hasImage) && step.signs.every(isLearned));
  }

  /// Index of the first step not done yet ([steps].length when all are).
  int currentStep(List<PathStep> steps) {
    final i = steps.indexWhere((s) => !isStepDone(s));
    return i < 0 ? steps.length : i;
  }

  // ---- Review (spaced repetition) -------------------------------------------
  // Every learned or missed sign has a box. A right answer moves it up a box
  // and the gap until it comes back grows: 1, 3, 7, 14, then 30 days. A wrong
  // answer sends it back to box 0, due again today.

  /// Days until the next review, by box.
  static const reviewDays = [0, 1, 3, 7, 14, 30];

  /// Most signs in one review session.
  static const reviewSessionSize = 10;

  /// 2 per right answer, plus 5 for finishing: 5–25.
  static int reviewXp(int correct) => 5 + 2 * correct;

  ReviewState? reviewOf(Sign s) => _reviews[s.key];

  /// Signs from [all] due today, the most often missed and most overdue first.
  /// Only signs with a picture: a review question shows the sign and asks
  /// for its meaning, and a text card would give the answer away.
  List<Sign> dueForReview(List<Sign> all) {
    final today = _dayKey(_today());
    final due = [
      for (final s in all)
        if (_reviews[s.key] case final r? when s.hasPicture && r.due.compareTo(today) <= 0) s,
    ];
    due.sort((a, b) {
      final ra = _reviews[a.key]!, rb = _reviews[b.key]!;
      return ra.box != rb.box ? ra.box.compareTo(rb.box) : ra.due.compareTo(rb.due);
    });
    return due;
  }

  /// Earliest day anything in [all] is due after today, for "next review in 3 days".
  DateTime? nextReview(List<Sign> all) {
    final today = _dayKey(_today());
    String? next;
    for (final s in all.where((s) => s.hasPicture)) {
      final d = _reviews[s.key]?.due;
      if (d != null && d.compareTo(today) > 0 && (next == null || d.compareTo(next) < 0)) next = d;
    }
    return next == null ? null : DateTime.parse(next);
  }

  /// Signs in the top box (answered right at 1, 3, 7 and 14 days).
  int masteredCount(List<Sign> all) => all.where((s) => (_reviews[s.key]?.box ?? 0) == reviewDays.length - 1).length;

  /// Updates the schedule after a question about [s] in a quiz or review.
  /// A right answer only counts once the sign is due, so a quiz just after
  /// learning doesn't skip the reviews.
  void recordAnswer(Sign s, {required bool correct}) {
    final r = _reviews[s.key];
    if (!correct) {
      _setReview(s.key, 0);
    } else if (r == null) {
      _setReview(s.key, 1);
    } else if (r.due.compareTo(_dayKey(_today())) <= 0) {
      _setReview(s.key, min(r.box + 1, reviewDays.length - 1));
    } else {
      return;
    }
    notifyListeners();
  }

  /// Saves a finished review session.
  void recordReview({required int correct}) {
    recordActivity();
    _addXp(reviewXp(correct), save: false);
    _bumpStat('reviews');
  }

  void _setReview(String key, int box) {
    final t = _today();
    _reviews[key] = ReviewState(
      box: box,
      due: _dayKey(DateTime(t.year, t.month, t.day + reviewDays[box])),
      time: DateTime.now().millisecondsSinceEpoch,
    );
    _saveReviews();
  }

  void _saveReviews() => _prefs.setString('reviews', jsonEncode(_reviews.map((k, v) => MapEntry(k, v.toJson()))));

  /// Gives learned signs without a schedule (learned before reviews existed,
  /// or on another phone) a first review, spread over the coming days so a
  /// big backlog doesn't land all at once.
  void _scheduleUnreviewed() {
    final missing = _learned.where((k) => !_reviews.containsKey(k)).toList()..sort();
    if (missing.isEmpty) return;
    final t = _today();
    for (var i = 0; i < missing.length; i++) {
      _reviews[missing[i]] = ReviewState(
        box: 1,
        due: _dayKey(DateTime(t.year, t.month, t.day + i ~/ reviewSessionSize)),
        // Oldest possible, so a schedule from the account always wins.
        time: 0,
      );
    }
    _saveReviews();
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
  /// A checkpoint quiz: quiz XP and stats, but no best score of its own.
  void recordCheckpointQuiz(int percent) {
    recordActivity();
    _addXp(quizXp(percent));
    _bumpStat('quizzes');
    if (percent == 100) _bumpStat('perfectQuizzes');
  }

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

  // ---- Sign Hangman ----------------------------------------------------------
  /// 4 XP per word guessed.
  static int hangmanXp(int solved) => 4 * solved;

  int get hangmanBestScore => _bestScores['hangman:score'] ?? 0;

  /// Saves a finished round and returns true if it is a new best score.
  bool recordHangman({required int score, required int solved}) {
    recordActivity();
    _addXp(hangmanXp(solved), save: false);
    _bumpStat('hangmanGames', save: false);
    _stats['hangmanWords'] = stat('hangmanWords') + solved;
    final best = score > hangmanBestScore;
    if (best) {
      _bestScores['hangman:score'] = score;
      _prefs.setString('bestScores', jsonEncode(_bestScores));
    }
    _saveStats();
    return best;
  }

  // ---- Sign Sort -------------------------------------------------------------
  /// 1 XP per sign sorted right.
  static int signSortXp(int correct) => correct;

  int get signSortBestScore => _bestScores['signsort:score'] ?? 0;

  /// Saves a finished game and returns true if it is a new best score.
  bool recordSignSort({required int score, required int correct}) {
    recordActivity();
    _addXp(signSortXp(correct), save: false);
    _bumpStat('signSortGames', save: false);
    _stats['signSortCorrect'] = stat('signSortCorrect') + correct;
    final best = score > signSortBestScore;
    if (best) {
      _bestScores['signsort:score'] = score;
      _prefs.setString('bestScores', jsonEncode(_bestScores));
    }
    _saveStats();
    return best;
  }

  // ---- Sign Puzzle -----------------------------------------------------------
  // Stats per game: wins by guesses used ("puzzleIn3"), and the win streak.
  // The current streak stays on this phone; the best one syncs.

  /// 1 XP plus 1 per guess left over: 2 (in six) – 7 (in one).
  static int puzzleXp({required bool won, required int guesses}) => won ? 1 + (7 - guesses) : 0;

  int get puzzlePlayed => stat('puzzleGames');

  int get puzzleWins => stat('puzzleWins');

  /// How many puzzles were solved in 1, 2, ... 6 guesses.
  List<int> get puzzleDistribution => [for (var n = 1; n <= 6; n++) stat('puzzleIn$n')];

  /// Games won in a row, up to the last one.
  int get puzzleStreak => _prefs.getInt('puzzleStreak') ?? 0;

  int get puzzleBestStreak => _bestScores['puzzle:streak'] ?? 0;

  /// Saves a finished game. Returns the XP earned.
  int recordPuzzle({required bool won, required int guesses}) {
    recordActivity();
    final xp = puzzleXp(won: won, guesses: guesses);
    _addXp(xp, save: false);
    _bumpStat('puzzleGames', save: false);
    final streak = won ? puzzleStreak + 1 : 0;
    _prefs.setInt('puzzleStreak', streak);
    if (won) {
      _bumpStat('puzzleWins', save: false);
      _bumpStat('puzzleIn$guesses', save: false);
      if (streak > puzzleBestStreak) {
        _bestScores['puzzle:streak'] = streak;
        _prefs.setString('bestScores', jsonEncode(_bestScores));
      }
    }
    _saveStats();
    return xp;
  }

  // ---- Odd One Out -----------------------------------------------------------
  /// 2 XP per right answer.
  static int oddOneOutXp(int correct) => 2 * correct;

  int get oddOneOutBestScore => _bestScores['oddoneout:score'] ?? 0;

  /// Saves a finished game and returns true if it is a new best score.
  bool recordOddOneOut({required int score, required int correct}) {
    recordActivity();
    _addXp(oddOneOutXp(correct), save: false);
    _bumpStat('oddOneOutGames', save: false);
    _stats['oddOneOutCorrect'] = stat('oddOneOutCorrect') + correct;
    final best = score > oddOneOutBestScore;
    if (best) {
      _bestScores['oddoneout:score'] = score;
      _prefs.setString('bestScores', jsonEncode(_bestScores));
    }
    _saveStats();
    return best;
  }

  // ---- Sign Builder ----------------------------------------------------------
  /// 3 XP per phrase built.
  static int signBuilderXp(int correct) => 3 * correct;

  int get signBuilderBestScore => _bestScores['signbuilder:score'] ?? 0;

  /// Saves a finished game and returns true if it is a new best score.
  bool recordSignBuilder({required int score, required int correct}) {
    recordActivity();
    _addXp(signBuilderXp(correct), save: false);
    _bumpStat('signBuilderGames', save: false);
    _stats['signBuilderPhrases'] = stat('signBuilderPhrases') + correct;
    final best = score > signBuilderBestScore;
    if (best) {
      _bestScores['signbuilder:score'] = score;
      _prefs.setString('bestScores', jsonEncode(_bestScores));
    }
    _saveStats();
    return best;
  }

  // ---- Word Search -----------------------------------------------------------
  /// 2 XP per word found, plus 5 for finishing the puzzle.
  static int wordSearchXp(int found, {required bool finished}) => 2 * found + (finished ? 5 : 0);

  int get wordSearchBestScore => _bestScores['wordsearch:score'] ?? 0;

  /// Saves a puzzle (finished or left early) and returns true if it is a new best score.
  bool recordWordSearch({required int score, required int found, required bool finished}) {
    recordActivity();
    _addXp(wordSearchXp(found, finished: finished), save: false);
    _bumpStat('wordSearchGames', save: false);
    _stats['wordSearchWords'] = stat('wordSearchWords') + found;
    final best = score > wordSearchBestScore;
    if (best) {
      _bestScores['wordsearch:score'] = score;
      _prefs.setString('bestScores', jsonEncode(_bestScores));
    }
    _saveStats();
    return best;
  }

  // ---- Freeze Frame ----------------------------------------------------------
  /// 2 XP per sign signed back.
  static int freezeFrameXp(int signed) => 2 * signed;

  int get freezeFrameBestScore => _bestScores['freezeframe:score'] ?? 0;

  /// Saves a finished game and returns true if it is a new best score.
  bool recordFreezeFrame({required int score, required int signed}) {
    recordActivity();
    _addXp(freezeFrameXp(signed), save: false);
    _bumpStat('freezeFrameGames', save: false);
    _stats['freezeFrameSigns'] = stat('freezeFrameSigns') + signed;
    final best = score > freezeFrameBestScore;
    if (best) {
      _bestScores['freezeframe:score'] = score;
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
  /// A co-op goal reached counts for "Dream Team" and earns the team bonus.
  void recordDuelResult(String duelId, {required bool won, bool coop = false}) {
    final counted = (_prefs.getStringList('countedDuels') ?? []).toSet();
    if (!counted.add(duelId)) return;
    _prefs.setStringList('countedDuels', counted.toList());
    if (!won) return;
    if (coop) {
      _addXp(coopBonusXp, save: false);
      _bumpStat('coopGoals');
    } else {
      _bumpStat('duelsWon');
    }
  }

  /// Co-op: 1 XP per sign made, and [coopBonusXp] each when the team
  /// reaches its goal.
  static int coopXp(int signs) => signs;
  static const coopBonusXp = 10;

  /// Saves this player's co-op turn.
  void recordCoop({required int signs}) {
    _addXp(coopXp(signs), save: false);
    countDuelPlayed();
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
    final goal = AppSettings.instance.dailyGoal;
    if (goal > 0 && _xpDays[day]! >= goal && _goalDays.add(day)) {
      _prefs.setStringList('goalDays', _goalDays.toList());
      _goalJustReached = true;
    }
    if (save) notifyListeners();
  }

  // ---- Daily goal --------------------------------------------------------------
  // Earn AppSettings.dailyGoal XP in a day. Days it was reached are kept
  // for the "Goal Getter" badge.

  bool get goalReachedToday => _goalDays.contains(_dayKey(_today()));

  /// Days the daily goal was reached.
  int get goalDaysCount => _goalDays.length;

  bool _goalJustReached = false;

  /// The goal was just reached and hasn't been celebrated yet.
  bool get goalPending => _goalJustReached;

  void takeGoal() => _goalJustReached = false;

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

  /// A missed day a streak freeze covered.
  bool isFrozenOn(DateTime day) => _frozenDays.contains(_dayKey(day));

  bool _countsForStreak(DateTime day) => isActiveOn(day) || isFrozenOn(day);

  bool get activeToday => isActiveOn(_today());

  /// Marks today as active (cheap to call often; saves once per day).
  void recordActivity() {
    final hour = DateTime.now().hour;
    if (hour >= 22 && stat('nightOwl') == 0) _bumpStat('nightOwl');
    if (hour < 7 && stat('earlyBird') == 0) _bumpStat('earlyBird');
    if (!_activeDays.contains(_dayKey(_today()))) _useFreezes();
    if (_activeDays.add(_dayKey(_today()))) {
      _addXp(xpDailyVisit, save: false);
      _prefs.setStringList('activeDays', _activeDays.toList());
      notifyListeners();
    }
  }

  List<DateTime> get _sortedActiveDays => _activeDays.map(DateTime.parse).toList()..sort();

  /// True if the user was active on a Saturday and the Sunday after it.
  bool get hadActiveWeekend =>
      _sortedActiveDays.any((d) => d.weekday == DateTime.saturday && isActiveOn(DateTime(d.year, d.month, d.day + 1)));

  /// True if the user ever came back after 7 or more days away.
  bool get cameBack {
    final days = _sortedActiveDays;
    for (var i = 1; i < days.length; i++) {
      if (days[i].difference(days[i - 1]).inDays > 7) return true;
    }
    return false;
  }

  /// Consecutive active (or frozen) days up to today. Still counts until the
  /// end of today if the user was active yesterday but not yet today.
  int get streak {
    var day = _today();
    if (!_countsForStreak(day)) day = DateTime(day.year, day.month, day.day - 1);
    var count = 0;
    while (_countsForStreak(day)) {
      count++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return count;
  }

  /// Longest run of consecutive active (or frozen) days ever.
  int get bestStreak {
    final days = {..._activeDays, ..._frozenDays}.map(DateTime.parse).toList()..sort();
    var best = 0, run = 0;
    DateTime? prev;
    for (final d in days) {
      run = prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  // ---- Shop ------------------------------------------------------------------
  // Coins are earned with XP (1 each) and spent in the shop; spending doesn't
  // lower XP, levels or the leaderboard. Collectibles are kept once bought;
  // one of each kind is selected ([_equipped], by kind name).

  static const maxFreezes = 2;

  // Admin grants add spendable coins without changing XP or leaderboard rank.
  int get coins => max(0, totalXp + stat('coinBonus') - stat('coinsSpent'));

  bool owns(ShopItem item) => _owned.contains(item.id) ||
      (item.kind == ShopKind.sticker && stickerUnlockedByProgress(BimoSticker.byId(item.id)!));

  bool stickerUnlockedByProgress(BimoSticker sticker) => switch (sticker.milestone) {
    StickerMilestone.learned5 => _learned.length >= 5,
    StickerMilestone.learned15 => _learned.length >= 15,
    StickerMilestone.learned30 => _learned.length >= 30,
    StickerMilestone.checkpoint1 => checkpointsPassed >= 1,
    StickerMilestone.checkpoint3 => checkpointsPassed >= 3,
    StickerMilestone.checkpoint5 => checkpointsPassed >= 5,
    StickerMilestone.quiz5 => stat('quizzes') >= 5,
    StickerMilestone.quiz10 => stat('quizzes') >= 10,
    StickerMilestone.perfect1 => stat('perfectQuizzes') >= 1,
    null => false,
  };

  List<String?> get placedStickers => List.generate(3, (slot) {
    final id = _equipped['sticker:$slot'];
    return BimoSticker.byId(id) == null ? null : id;
  });

  void placeSticker(int slot, BimoSticker? sticker) {
    if (slot < 0 || slot >= 3) return;
    if (sticker != null && !owns(ShopItem.byId(sticker.id)!)) return;
    if (sticker == null) {
      _equipped['sticker:$slot'] = '';
    } else {
      for (var other = 0; other < 3; other++) {
        if (_equipped['sticker:$other'] == sticker.id) _equipped['sticker:$other'] = '';
      }
      _equipped['sticker:$slot'] = sticker.id;
    }
    _saveEquipped();
    notifyListeners();
  }

  /// The selected shop item of [kind], if any. (Outfits: see [wornIn].)
  ShopItem? worn(ShopKind kind) => ShopItem.byId(_equipped[kind.name]);

  static String _slotKey(OutfitSlot slot) => 'outfit:${slot.name}';

  /// The outfit worn in [slot], if any (even if a costume hides it).
  ShopItem? wornIn(OutfitSlot slot) => ShopItem.byId(_equipped[_slotKey(slot)]);

  /// Whether [item] is being worn or used.
  bool isWearing(ShopItem item) => item.kind == ShopKind.sticker
      ? placedStickers.contains(item.id)
      : item.kind == ShopKind.outfit ? _equipped[_slotKey(item.slot!)] == item.id : _equipped[item.kind.name] == item.id;

  /// The visual items showing on Bimo. A costume hides head, face, palm and
  /// wrist outfits, while the selected floating effect remains visible.
  List<String> get visibleOutfits {
    final costume = wornIn(OutfitSlot.costume) != null;
    return [
      for (final slot in OutfitSlot.values)
        if (!(costume && slot.underCostume)) ?_equipped[_slotKey(slot)],
      if (BimoEffect.byId(_equipped[ShopKind.effect.name]) case final effect?) effect.id,
    ];
  }

  int get freezesLeft => max(0, stat('freezesBought') - stat('freezesUsed'));

  bool canBuy(ShopItem item) =>
      coins >= item.price && (item.kind == ShopKind.freeze ? freezesLeft < maxFreezes : !owns(item));

  /// Buys [item] and equips wearable items. Returns false if it can't be bought.
  bool buy(ShopItem item) {
    if (!canBuy(item)) return false;
    _stats['coinsSpent'] = stat('coinsSpent') + item.price;
    if (item.kind == ShopKind.freeze) {
      _stats['freezesBought'] = stat('freezesBought') + 1;
    } else {
      _owned.add(item.id);
      _prefs.setStringList('owned', _owned.toList());
      if (item.kind != ShopKind.sticker) _put(item);
      _saveEquipped();
    }
    _saveStats();
    return true;
  }

  /// Wears [item] (already bought), or takes off whatever of [kind] is worn
  /// (for outfits: everything, back to the original Bimo).
  void wear(ShopKind kind, ShopItem? item) {
    if (kind == ShopKind.sticker) return;
    if (item != null && !owns(item)) return;
    if (item != null) {
      _put(item);
    } else if (kind == ShopKind.outfit) {
      _equipped.removeWhere((k, _) => k.startsWith('outfit:'));
    } else if (kind == ShopKind.effect) {
      _equipped[kind.name] = '';
    } else {
      _equipped.remove(kind.name);
    }
    _saveEquipped();
    notifyListeners();
  }

  /// Takes off the outfit in [slot].
  void takeOff(OutfitSlot slot) {
    _equipped.remove(_slotKey(slot));
    _saveEquipped();
    notifyListeners();
  }

  void _put(ShopItem item) {
    final slot = item.slot;
    if (slot == null) {
      _equipped[item.kind.name] = item.id;
      return;
    }
    _equipped[_slotKey(slot)] = item.id;
    // Putting on a hat (say) takes the costume off, so it shows.
    if (slot.underCostume) _equipped.remove(_slotKey(OutfitSlot.costume));
  }

  /// Move older outfit and effect selections into their current shop slots.
  void _migrateOutfit() {
    final old = ShopItem.byId(_equipped.remove('outfit'));
    if (old?.slot case final slot?) _equipped.putIfAbsent(_slotKey(slot), () => old!.id);
    final oldEffect = _equipped.remove('outfit:effect');
    if (BimoEffect.byId(oldEffect) case final effect?) {
      _equipped.putIfAbsent(ShopKind.effect.name, () => effect.id);
    }
    // Items no longer sold (or unknown) are dropped.
    _equipped.removeWhere((k, v) => k.startsWith('outfit:') && ShopItem.byId(v) == null);
  }

  void _saveEquipped() {
    _prefs.setString('equipped', jsonEncode(_equipped));
    _showWorn();
  }

  void _showWorn() {
    wornOutfits.value = visibleOutfits;
    wornDance.value = worn(ShopKind.dance)?.id;
    wornPet.value = worn(ShopKind.pet)?.id;
    wornExpression.value = worn(ShopKind.expression)?.id;
    wornSong.value = worn(ShopKind.song)?.id;
    wornBubble.value = worn(ShopKind.bubble)?.id;
  }

  /// Covers missed days since the streak's last day with streak freezes, if
  /// there are enough for all of them (today doesn't count: it isn't over).
  void _useFreezes() {
    final today = _today();
    DateTime? last;
    for (final key in {..._activeDays, ..._frozenDays}) {
      final d = DateTime.parse(key);
      if (d.isBefore(today) && (last == null || d.isAfter(last))) last = d;
    }
    if (last == null) return;
    final missed = [
      for (
        var d = DateTime(last.year, last.month, last.day + 1);
        d.isBefore(today);
        d = DateTime(d.year, d.month, d.day + 1)
      )
        _dayKey(d),
    ];
    if (missed.isEmpty || missed.length > freezesLeft) return;
    _frozenDays.addAll(missed);
    _stats['freezesUsed'] = stat('freezesUsed') + missed.length;
    _prefs.setStringList('frozenDays', _frozenDays.toList());
    _prefs.setString('stats', jsonEncode(_stats));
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
    'reviews': _reviews.map((k, v) => MapEntry(k, v.toJson())),
    'goalDays': _goalDays.toList(),
    'owned': _owned.toList(),
    'equipped': _equipped,
    'frozenDays': _frozenDays.toList(),
    'checkpoints': _checkpoints.toList(),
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
    _goalDays.addAll(strings('goalDays'));
    _owned.addAll(strings('owned'));
    _frozenDays.addAll(strings('frozenDays'));
    _checkpoints.addAll(strings('checkpoints'));
    // What's worn on this phone wins; the account fills in the rest.
    ((json['equipped'] as Map?) ?? const {}).forEach((k, v) {
      if (v is String) _equipped.putIfAbsent(k as String, () => v);
    });
    _equipped.remove('theme');
    _migrateOutfit();
    // Per sign, the most recently answered schedule wins.
    ((json['reviews'] as Map?) ?? const {}).forEach((k, v) {
      final r = ReviewState.fromJson((v as Map).cast<String, dynamic>());
      if (r.time > (_reviews[k]?.time ?? -1)) _reviews[k as String] = r;
    });
    _scheduleUnreviewed();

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
    _reviews.clear();
    _goalDays.clear();
    _owned.clear();
    _equipped.clear();
    _frozenDays.clear();
    _checkpoints.clear();
    _goalJustReached = false;
    _prefs.remove('puzzleStreak');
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
      ..setString('xpDays', jsonEncode(_xpDays))
      ..setStringList('goalDays', _goalDays.toList())
      ..setStringList('owned', _owned.toList())
      ..setString('equipped', jsonEncode(_equipped))
      ..setStringList('frozenDays', _frozenDays.toList())
      ..setStringList('checkpoints', _checkpoints.toList());
    _showWorn();
    _saveReviews();
    notifyListeners();
  }
}
