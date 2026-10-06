import 'dart:math';

import 'package:bim_app/services/bimo_says_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each round won adds one sign, never the same twice in a row', () {
    final g = BimoSaysGame(labels: ['A', 'B', 'C'], random: Random(2));
    expect(g.sequence, hasLength(1));
    for (var i = 0; i < 20; i++) {
      g.win();
    }
    expect(g.sequence, hasLength(21));
    expect(g.rounds, 20);
    expect(g.longest, 20);
    for (var i = 1; i < g.sequence.length; i++) {
      expect(g.sequence[i], isNot(g.sequence[i - 1]));
    }
  });

  test('losing costs a life and keeps the sequence', () {
    final g = BimoSaysGame(labels: ['A', 'B'], random: Random(2))..win();
    final before = List.of(g.sequence);
    g
      ..lose()
      ..lose();
    expect(g.sequence, before);
    expect(g.over, isFalse);
    g.lose();
    expect(g.over, isTrue);
  });

  test('tracker follows the sequence and ignores other signs', () {
    final t = SequenceTracker(['A', 'B', 'A']);
    expect(t.add('C'), isFalse);
    expect(t.add('A'), isTrue);
    expect(t.add('A'), isFalse); // still holding A
    expect(t.add('B'), isTrue);
    expect(t.add('A'), isTrue);
    expect(t.finished, isTrue);
  });

  test('showing gets quicker for longer sequences', () {
    final g = BimoSaysGame(labels: ['A', 'B'], random: Random(2));
    final first = g.showTime;
    for (var i = 0; i < 6; i++) {
      g.win();
    }
    expect(g.showTime, lessThan(first));
  });
}
