import 'dart:math';

import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/true_false_game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  const yes = TfCard(sign: 'alphabet:A', shown: 'alphabet:A');
  const no = TfCard(sign: 'alphabet:A', shown: 'alphabet:B');

  test('right answers score more in a streak; wrong ones cost time', () {
    final g = TrueFalseGame([yes, no, yes, yes]);
    expect(g.answer(saysTrue: true), (right: true, points: 10));
    expect(g.answer(saysTrue: false), (right: true, points: 12));
    expect(g.answer(saysTrue: true), (right: true, points: 14));
    expect(g.bestStreak, 3);
    expect(g.answer(saysTrue: false), (right: false, points: 0)); // it was true
    expect(g.streak, 0);
    expect(g.timeLeft, TrueFalseGame.seconds - TrueFalseGame.penalty);
    expect(g.mistakes, [yes]);
    expect(g.score, 36);
    expect(g.correct, 3);
  });

  test('time runs out', () {
    final g = TrueFalseGame([yes]);
    g.tick(59);
    expect(g.over, isFalse);
    g.tick(2);
    expect(g.over, isTrue);
    expect(g.timeLeft, 0);
  });

  test('cards: about half true, false ones show another meaning of the same kind', () async {
    final signs = await SignRepository.instance.all();
    final byKey = {for (final s in signs) s.key: s};
    final cards = await TrueFalseGame.makeCards(signs, count: 200, random: Random(3));
    expect(cards, hasLength(200));
    final trueOnes = cards.where((c) => c.isTrue).length;
    expect(trueOnes, inInclusiveRange(70, 130));
    for (final c in cards.where((c) => !c.isTrue)) {
      expect(byKey[c.shown]!.mode, byKey[c.sign]!.mode);
      expect(byKey[c.shown]!.english, isNot(byKey[c.sign]!.english));
    }
    for (var i = 1; i < cards.length; i++) {
      expect(cards[i].sign, isNot(cards[i - 1].sign));
    }
    final back = TfCard.fromJson(cards.first.toJson());
    expect((back.sign, back.shown), (cards.first.sign, cards.first.shown));
  });
}
