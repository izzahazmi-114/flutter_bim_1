import 'dart:math';

import 'package:bim_app/services/defender_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DefenderGame game() => DefenderGame(letters: ['A', 'B', 'C', 'D', 'E'], random: Random(1));

  void run(DefenderGame g, double seconds) {
    for (var t = 0.0; t < seconds; t += 0.05) {
      g.update(0.05);
    }
  }

  test('meteors fall and cost a life when they land', () {
    final g = game();
    run(g, 1);
    expect(g.meteors, hasLength(1));
    run(g, g.fallSeconds + 0.5);
    expect(g.lives, 2);
    expect(g.blasts.any((b) => b.kind == BlastKind.ground), isTrue);
  });

  test('signing a letter blasts it and scores', () {
    final g = game();
    run(g, 1);
    final letter = g.meteors.single.letter;
    expect(g.sign('Z'), isNull);
    expect(g.sign(letter), isNotNull);
    expect(g.meteors, isEmpty);
    expect(g.blasted, 1);
    expect(g.score, greaterThan(10));
    expect(g.history, [letter]);
  });

  test('one long hold blasts only one meteor of a letter', () {
    final g = DefenderGame(letters: ['A'], random: Random(1));
    run(g, 1);
    expect(g.sign('A'), isNotNull);
    // A second A falls while the hand still shows A.
    run(g, g.spawnEvery + 0.1);
    expect(g.meteors.single.letter, 'A');
    expect(g.sign('A'), isNull);
    // Hand relaxes, then signs A again.
    g.sign(null);
    expect(g.sign('A'), isNotNull);
  });

  test('levels speed up and the game ends after 3 lives', () {
    final g = game();
    final slow = g.fallSeconds;
    g.blasted = DefenderGame.perLevel * 3;
    expect(g.level, 4);
    expect(g.fallSeconds, lessThan(slow));
    expect(g.maxMeteors, greaterThan(2));
    run(g, 60);
    expect(g.over, isTrue);
    expect(g.lives, 0);
  });
}
