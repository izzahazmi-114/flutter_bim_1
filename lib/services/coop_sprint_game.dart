import 'dart:math';

import 'package:flutter/foundation.dart';

/// One player's turn in a Co-op Duel, without any UI so it can be tested:
/// sign the shown sign to the camera, then the next, for [seconds]. Skipping
/// is allowed. A sign only counts once the camera sees it while it's shown.
class CoopSprint extends ChangeNotifier {
  CoopSprint({required this.labels, this.partnerSigns = 0}) : assert(labels.isNotEmpty);

  /// Seconds per player; two players make the team's two minutes.
  static const seconds = 60.0;

  /// Signs the team needs together.
  static const goal = 30;

  /// Signs in a duel's list: more than anyone can make in a minute.
  static const listLength = 80;

  /// What to sign, in order (labels such as "K" or "7").
  final List<String> labels;

  /// What the teammate already made (0 if they haven't played yet).
  final int partnerSigns;

  int index = 0;
  int signed = 0;
  int skips = 0;
  double timeLeft = seconds;

  /// Game time of the last right sign, for a little "+1" pop.
  double? lastSignedAt;

  /// Game time in seconds.
  double time = 0;

  String get current => labels[index % labels.length];

  bool get over => timeLeft <= 0;

  int get teamTotal => partnerSigns + signed;

  /// Signs this player still needs for the team to reach the goal.
  int get needed => max(0, goal - teamTotal);

  /// [listLength] labels from [pool], shuffled, never the same twice in a row.
  static List<String> makeList(List<String> pool, Random random) {
    assert(pool.length >= 2);
    final list = <String>[];
    while (list.length < listLength) {
      final round = [...pool]..shuffle(random);
      if (list.isNotEmpty && round.first == list.last) round.add(round.removeAt(0));
      list.addAll(round);
    }
    return list.take(listLength).toList();
  }

  void update(double dt) {
    if (over) return;
    time += dt;
    timeLeft = max(0, timeLeft - dt);
    notifyListeners();
  }

  /// The camera's steady sign changed. Returns true if it was the one shown.
  bool sign(String? label) {
    if (over || label != current) return false;
    signed++;
    index++;
    lastSignedAt = time;
    notifyListeners();
    return true;
  }

  void skip() {
    if (over) return;
    skips++;
    index++;
    notifyListeners();
  }
}
