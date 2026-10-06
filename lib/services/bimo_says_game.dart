import 'dart:math';

/// Checks signs from the camera against a sequence, one at a time. Signs
/// that aren't next are ignored (the camera can flicker between signs), and
/// a sign only counts again after the hand shows something else.
class SequenceTracker {
  SequenceTracker(this.items);

  final List<String> items;
  int done = 0;
  String? _waitForChange;

  bool get finished => done == items.length;

  String? get next => finished ? null : items[done];

  /// Feed every change of the stable label (null = no sign). Returns true
  /// when it was the next sign in the sequence.
  bool add(String? label) {
    if (label != _waitForChange) _waitForChange = null;
    if (finished || label == null || _waitForChange != null || label != items[done]) return false;
    done++;
    _waitForChange = label;
    return true;
  }
}

/// Bimo Says rules: Bimo shows a sequence of signs, the player signs them
/// back in order. Each round won adds one more sign; a round lost costs a
/// life and the same sequence is tried again.
class BimoSaysGame {
  BimoSaysGame({required this.labels, Random? random, this.lives = 3}) : _random = random ?? Random() {
    _addSign();
  }

  /// Signs that can be asked (ones the camera can recognise).
  final List<String> labels;
  final Random _random;

  int lives;
  final sequence = <String>[];

  /// Rounds won.
  int rounds = 0;

  /// Longest sequence signed back correctly.
  int get longest => rounds == 0 ? 0 : sequence.length - 1;

  bool get over => lives <= 0;

  /// How long Bimo shows each sign: 1.6 s, a little quicker every round.
  Duration get showTime => Duration(milliseconds: max(800, 1600 - 80 * (sequence.length - 1)));

  /// Time to sign each item before the round is lost.
  static const signTime = Duration(seconds: 10);

  SequenceTracker attempt() => SequenceTracker(List.unmodifiable(sequence));

  void win() {
    rounds++;
    _addSign();
  }

  void lose() => lives = max(0, lives - 1);

  /// Never the same sign twice in a row: that's hard to show and to sign.
  void _addSign() {
    final last = sequence.isEmpty ? null : sequence.last;
    final choices = labels.where((l) => l != last).toList();
    sequence.add(choices[_random.nextInt(choices.length)]);
  }
}
