import 'dart:math';

import 'package:flutter/foundation.dart';

import 'speed_run_words.dart';

enum Guess { right, wrong, repeat }

/// Sign Hangman rules, without any UI so they can be tested: guess each word
/// of a round by fingerspelling letters. Every wrong letter pops one of
/// Bimo's [balloons]; when they are all gone the word is lost. Letters
/// already tried cost nothing.
class HangmanGame extends ChangeNotifier {
  HangmanGame({required this.words}) : assert(words.isNotEmpty);

  static const balloons = 6;
  static const roundSize = 5;

  /// Shortest first, so a round warms up.
  final List<SpeedRunWord> words;

  int index = 0;
  int score = 0;

  /// Right or wrong per finished word.
  final results = <bool>[];

  /// Letters tried for the current word, in order.
  final tried = <String>[];

  String? _waitForChange;

  /// Up to [roundSize] words from [all] that can be spelled with [letters]
  /// (the ones the camera can recognise), 3–8 letters long.
  static List<SpeedRunWord> pickRound(List<SpeedRunWord> all, Set<String> letters, Random random) {
    final usable = {
      for (final w in all)
        if (w.word.length >= 3 && w.word.length <= 8 && w.word.split('').every(letters.contains)) w.word: w,
    }.values.toList()..shuffle(random);
    return usable.take(roundSize).toList()..sort((a, b) => a.word.length.compareTo(b.word.length));
  }

  SpeedRunWord get current => words[index];

  String get word => current.word;

  List<String> get wrong => [
    for (final l in tried)
      if (!word.contains(l)) l,
  ];

  int get balloonsLeft => balloons - wrong.length;

  /// The word with unguessed letters as null.
  List<String?> get revealed => [for (final l in word.split('')) tried.contains(l) ? l : null];

  bool get solved => word.split('').every(tried.contains);

  bool get lost => balloonsLeft <= 0 || _gaveUp;
  bool _gaveUp = false;

  bool get wordOver => solved || lost;

  bool get isLastWord => index == words.length - 1;

  bool get over => results.length == words.length;

  int get solvedCount => results.where((r) => r).length;

  /// Points for solving the current word now: 10, plus 5 per balloon left.
  int get wordPoints => 10 + 5 * balloonsLeft;

  /// Feed every change of the camera's stable letter (null = no sign).
  /// Returns what the letter did, or null if it didn't count: no sign, the
  /// word is over, or the hand still shows the letter just used (one long
  /// hold counts once).
  Guess? sign(String? label) {
    if (label != _waitForChange) _waitForChange = null;
    if (label == null || wordOver || _waitForChange != null) return null;
    _waitForChange = label;
    if (tried.contains(label)) return Guess.repeat;
    tried.add(label);
    final right = word.contains(label);
    if (wordOver) _finishWord();
    notifyListeners();
    return right ? Guess.right : Guess.wrong;
  }

  /// Ends the current word as lost.
  void giveUp() {
    if (wordOver) return;
    _gaveUp = true;
    _finishWord();
    notifyListeners();
  }

  void _finishWord() {
    if (solved) score += wordPoints;
    results.add(solved);
  }

  /// Moves on after a finished word.
  void next() {
    if (!wordOver || isLastWord) return;
    index++;
    tried.clear();
    _gaveUp = false;
    _waitForChange = null;
    notifyListeners();
  }
}
