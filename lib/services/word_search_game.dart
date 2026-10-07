import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';

/// A grid position.
typedef Cell = ({int row, int col});

/// Where a word sits in the grid: its first cell and direction.
@immutable
class Placement {
  const Placement(this.sign, this.start, this.dRow, this.dCol);

  final Sign sign;
  final Cell start;
  final int dRow;
  final int dCol;

  String get word => sign.label;

  List<Cell> get cells => [
    for (var i = 0; i < word.length; i++) (row: start.row + dRow * i, col: start.col + dCol * i),
  ];
}

/// Word Search rules, without any UI so they can be tested: Malay words are
/// hidden in a letter grid and the clues are their signs. Select a word by
/// its first and last letter (in either order).
class WordSearchGame extends ChangeNotifier {
  WordSearchGame._(this.grid, this.placements);

  static const size = 8;
  static const wordCount = 5;
  static const minLength = 3;
  static const maxLength = 7;

  /// Left to right, top to bottom, and diagonally down-right: easy to read.
  static const _directions = [(0, 1), (1, 0), (1, 1)];

  /// Letters by row, then column.
  final List<List<String>> grid;
  final List<Placement> placements;

  final found = <String>{};

  /// Words whose clue meaning was shown (each costs [hintCost]).
  final hinted = <String>{};

  /// Points: 20 per word, minus 10 per hint; plus a time bonus at the end.
  static const pointsPerWord = 20;
  static const hintCost = 10;

  /// Words that fit: single-word signs with a picture, letters only.
  static List<Sign> candidates(List<Sign> signs) => [
    for (final s in signs)
      if (s.mode == SignMode.word && s.hasPicture && RegExp('^[A-Z]{$minLength,$maxLength}\$').hasMatch(s.label)) s,
  ];

  /// A new puzzle with up to [wordCount] words from [signs].
  factory WordSearchGame.generate(List<Sign> signs, Random random) {
    final grid = List.generate(size, (_) => List<String?>.filled(size, null));
    final placements = <Placement>[];
    final pool = candidates(signs)..shuffle(random);
    for (final sign in pool) {
      if (placements.length == wordCount) break;
      final p = _place(grid, sign, random);
      if (p != null) placements.add(p);
    }
    const letters = 'ABCDEFGHIJKLMNOPRSTUWY';
    return WordSearchGame._([
      for (final row in grid) [for (final l in row) l ?? letters[random.nextInt(letters.length)]],
    ], placements);
  }

  /// Puts [sign]'s word in [grid] where it fits (crossing other words only on
  /// matching letters), or returns null after enough tries.
  static Placement? _place(List<List<String?>> grid, Sign sign, Random random) {
    final word = sign.label;
    for (var attempt = 0; attempt < 200; attempt++) {
      final (dRow, dCol) = _directions[random.nextInt(_directions.length)];
      final maxRow = size - (dRow == 0 ? 1 : word.length);
      final maxCol = size - (dCol == 0 ? 1 : word.length);
      if (maxRow < 0 || maxCol < 0) return null;
      final p = Placement(sign, (row: random.nextInt(maxRow + 1), col: random.nextInt(maxCol + 1)), dRow, dCol);
      final cells = p.cells;
      var fits = true;
      for (var i = 0; i < cells.length && fits; i++) {
        final here = grid[cells[i].row][cells[i].col];
        fits = here == null || here == word[i];
      }
      if (!fits) continue;
      for (var i = 0; i < cells.length; i++) {
        grid[cells[i].row][cells[i].col] = word[i];
      }
      return p;
    }
    return null;
  }

  bool get done => found.length == placements.length;

  /// Cells on the straight line from [a] to [b], or null if they aren't in
  /// a row, column or diagonal.
  static List<Cell>? line(Cell a, Cell b) {
    final dr = b.row - a.row, dc = b.col - a.col;
    if (dr != 0 && dc != 0 && dr.abs() != dc.abs()) return null;
    final steps = max(dr.abs(), dc.abs());
    return [for (var i = 0; i <= steps; i++) (row: a.row + dr.sign * i, col: a.col + dc.sign * i)];
  }

  /// Selects from [a] to [b]. Returns the placement found, if the letters
  /// spell a hidden word not found yet (read either way).
  Placement? select(Cell a, Cell b) {
    final cells = line(a, b);
    if (cells == null) return null;
    final text = cells.map((c) => grid[c.row][c.col]).join();
    final reversed = text.split('').reversed.join();
    for (final p in placements) {
      if (found.contains(p.word)) continue;
      if (p.word == text || p.word == reversed) {
        found.add(p.word);
        notifyListeners();
        return p;
      }
    }
    return null;
  }

  /// Shows the meaning of [p]'s clue, once per word.
  void hint(Placement p) {
    if (found.contains(p.word) || !hinted.add(p.word)) return;
    notifyListeners();
  }

  /// 0–90 bonus for finishing fast: full under 60 s, nothing after 150 s.
  static int timeBonus(int seconds) => min(90, max(0, 150 - seconds));

  /// Score so far, with [seconds] taken if [done].
  int score({required int seconds}) =>
      max(0, found.length * pointsPerWord - hinted.length * hintCost + (done ? timeBonus(seconds) : 0));
}
