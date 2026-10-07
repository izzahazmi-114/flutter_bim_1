import 'dart:math';

import 'package:flutter/foundation.dart';

enum FramePhase {
  /// The sign's picture is showing.
  flash,

  /// Hidden: sign it from memory.
  recall,

  /// Just signed right / ran out of time; the answer is shown for a moment.
  right,
  missed,
}

/// Freeze Frame rules, without any UI so they can be tested: a sign's
/// picture flashes (shorter every round), then hides, and the player signs
/// it back to the camera before time runs out. Running out costs a life.
/// Call [update] every frame.
class FreezeFrameGame extends ChangeNotifier {
  FreezeFrameGame({required this.labels, Random? random, this.lives = 3})
    : assert(labels.length > 1),
      _random = random ?? Random() {
    _newTarget();
  }

  /// Seconds to sign it once hidden.
  static const recallSeconds = 8.0;

  /// Seconds the answer stays up between rounds.
  static const resultSeconds = 1.4;

  /// Signs that can be asked (ones the camera can recognise).
  final List<String> labels;
  final Random _random;

  int lives;
  int score = 0;

  /// Signs signed right.
  int signed = 0;

  /// 1-based.
  int round = 1;

  FramePhase phase = FramePhase.flash;

  /// Seconds since [phase] began.
  double time = 0;

  late String target;

  /// Points the last right answer earned.
  int lastPoints = 0;

  /// The camera's current sign, so one already held when the picture hides counts.
  String? _held;

  bool get over => lives <= 0 && phase == FramePhase.missed && time >= resultSeconds;

  /// 2 s on round 1, 0.15 s less each round, never under 0.4 s.
  double get flashSeconds => max(0.4, 2.0 - 0.15 * (round - 1));

  /// Fraction of the current phase's time used (for countdown bars).
  double get progress => switch (phase) {
    FramePhase.flash => time / flashSeconds,
    FramePhase.recall => time / recallSeconds,
    _ => time / resultSeconds,
  }.clamp(0.0, 1.0);

  void update(double dt) {
    if (over) return;
    time += dt;
    switch (phase) {
      case FramePhase.flash when time >= flashSeconds:
        _enter(FramePhase.recall);
        if (_held == target) _right();
      case FramePhase.recall when time >= recallSeconds:
        lives = max(0, lives - 1);
        _enter(FramePhase.missed);
      case FramePhase.right || FramePhase.missed when time >= resultSeconds && lives > 0:
        round++;
        _newTarget();
        _enter(FramePhase.flash);
      default:
        break;
    }
    notifyListeners();
  }

  /// Feed every change of the camera's stable label (null = no sign).
  /// Returns true if it was the hidden sign, signed in time.
  bool sign(String? label) {
    _held = label;
    if (phase != FramePhase.recall || label != target) return false;
    _right();
    notifyListeners();
    return true;
  }

  void _right() {
    // 10, plus up to 5 for signing it quickly.
    lastPoints = 10 + (5 * (1 - time / recallSeconds)).round();
    score += lastPoints;
    signed++;
    _enter(FramePhase.right);
  }

  void _enter(FramePhase p) {
    phase = p;
    time = 0;
  }

  void _newTarget() {
    final choices = labels.where((l) => l != _lastTarget).toList();
    target = choices[_random.nextInt(choices.length)];
    _lastTarget = target;
  }

  String? _lastTarget;
}
