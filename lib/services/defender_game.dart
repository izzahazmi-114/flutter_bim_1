import 'dart:math';

import 'package:flutter/foundation.dart';

/// A letter falling towards the ground. Positions are fractions of the play
/// area: x 0 (left) – 1 (right), y 0 (top) – 1 (ground).
class Meteor {
  Meteor({required this.id, required this.letter, required this.x, required this.speed});

  final int id;
  final String letter;
  final double x;

  /// Fraction of the height per second.
  final double speed;
  double y = 0;
}

enum BlastKind { hit, ground, levelUp }

/// Something to draw for a moment: an explosion, a meteor landing, or the
/// level-up banner. [born] is in game time (seconds).
class Blast {
  Blast({required this.kind, required this.x, required this.y, required this.born, this.points = 0, this.combo = 0});

  final BlastKind kind;
  final double x;
  final double y;
  final double born;
  final int points;
  final int combo;
}

/// Sign Defender rules, without any UI so they can be tested: letters fall,
/// signing a letter blasts the lowest meteor with it, a meteor that lands
/// costs a life. Every [perLevel] blasts the level goes up: meteors fall
/// faster and more fall at once. Call [update] every frame.
class DefenderGame extends ChangeNotifier {
  DefenderGame({required this.letters, Random? random, this.lives = 3}) : _random = random ?? Random();

  static const perLevel = 5;

  /// Letters that can fall (ones the camera can recognise).
  final List<String> letters;
  final Random _random;

  int lives;
  int score = 0;
  int blasted = 0;
  int combo = 0;
  int bestCombo = 0;

  /// Seconds since the game started.
  double time = 0;

  /// When the last meteor landed (for the screen shake), or null.
  double? lastGroundHit;

  final meteors = <Meteor>[];
  final blasts = <Blast>[];

  /// Each letter blasted, in order.
  final history = <String>[];

  /// Called when a meteor lands, so the screen can play a sound.
  VoidCallback? onGround;

  double _nextSpawn = 0.8;
  int _ids = 0;
  String? _waitForChange;

  int get level => 1 + blasted ~/ perLevel;

  bool get over => lives <= 0;

  /// Time for a meteor to fall all the way: 11 s at level 1, down to 4.5 s.
  double get fallSeconds => max(4.5, 11 - (level - 1) * 0.9);

  double get spawnEvery => max(1.5, 4.0 - (level - 1) * 0.35);

  /// 2 at once on levels 1–2, then one more every 2 levels, at most 4.
  int get maxMeteors => min(4, 2 + (level - 1) ~/ 2);

  void update(double dt) {
    if (over) return;
    time += dt;
    if (time >= _nextSpawn) {
      if (meteors.length < maxMeteors) _spawn();
      _nextSpawn = time + spawnEvery;
    }
    for (final m in meteors) {
      m.y += m.speed * dt;
    }
    final landed = meteors.where((m) => m.y >= 1).toList();
    for (final m in landed) {
      meteors.remove(m);
      lives = max(0, lives - 1);
      combo = 0;
      lastGroundHit = time;
      blasts.add(Blast(kind: BlastKind.ground, x: m.x, y: 1, born: time));
    }
    if (landed.isNotEmpty) onGround?.call();
    blasts.removeWhere((b) => time - b.born > 1.6);
    notifyListeners();
  }

  void _spawn() {
    final onScreen = meteors.map((m) => m.letter).toSet();
    final choices = letters.where((l) => !onScreen.contains(l)).toList();
    if (choices.isEmpty) return;
    // Away from other meteors, so letters don't overlap.
    var x = 0.5;
    for (var i = 0; i < 8; i++) {
      x = 0.14 + _random.nextDouble() * 0.72;
      if (meteors.every((m) => (m.x - x).abs() > 0.22)) break;
    }
    meteors.add(Meteor(id: _ids++, letter: choices[_random.nextInt(choices.length)], x: x, speed: 1 / fallSeconds));
  }

  /// Feed every change of the camera's stable letter (null = no sign).
  /// Blasts the lowest meteor with that letter and returns it. The same
  /// letter only counts again after the hand shows something else, so one
  /// long hold can't blast two meteors.
  Meteor? sign(String? label) {
    if (label != _waitForChange) _waitForChange = null;
    if (over || label == null || _waitForChange != null) return null;
    final targets = meteors.where((m) => m.letter == label).toList();
    if (targets.isEmpty) return null;
    final m = targets.reduce((a, b) => a.y >= b.y ? a : b);
    final levelBefore = level;
    meteors.remove(m);
    _waitForChange = label;
    blasted++;
    combo++;
    bestCombo = max(bestCombo, combo);
    history.add(m.letter);
    // More for higher levels, for combos and for blasting it early.
    final points = 10 * levelBefore + 5 * (combo - 1) + ((1 - m.y) * 10).round();
    score += points;
    blasts.add(Blast(kind: BlastKind.hit, x: m.x, y: m.y, born: time, points: points, combo: combo));
    if (level > levelBefore) blasts.add(Blast(kind: BlastKind.levelUp, x: 0.5, y: 0.4, born: time));
    notifyListeners();
    return m;
  }
}
