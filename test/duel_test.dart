import 'dart:math';

import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/duel_play_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/duel_service.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/speed_run_words.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DuelPlayer _player(String id, {int? score, int? time}) =>
    DuelPlayer(userId: id, name: id, score: score, timeMs: time, finished: score != null);

Duel _duel(List<DuelPlayer> players, {List<DuelQuestion> questions = const [], DuelGame game = DuelGame.quiz}) => Duel(
  id: 'd',
  code: 'ABC234',
  mode: SignMode.alphabet,
  game: game,
  content: [for (final q in questions) q.toJson()],
  createdAt: DateTime(2026),
  expiresAt: DateTime.now().add(const Duration(days: 1)),
  players: players,
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await AppSettings.instance.init(prefs);
    await UserData.instance.init(prefs);
    AppSettings.instance.soundEffects = false;
  });

  test('points: 100 for right plus up to 50 for speed, 0 for wrong', () {
    expect(DuelService.points(correct: true, left: DuelService.questionTime), 150);
    expect(DuelService.points(correct: true, left: Duration.zero), 100);
    expect(DuelService.points(correct: false, left: DuelService.questionTime), 0);
  });

  test('questions: 10 different signs, 4 options with one right meaning', () async {
    final signs = await SignRepository.instance.byMode(SignMode.alphabet);
    final qs = await DuelService.makeQuestions(signs, random: Random(5));
    expect(qs, hasLength(DuelService.questionCount));
    expect(qs.map((q) => q.answer).toSet(), hasLength(DuelService.questionCount));
    final byKey = {for (final s in signs) s.key: s};
    for (final q in qs) {
      expect(q.options, hasLength(4));
      expect(q.options.toSet(), hasLength(4));
      expect(q.options, contains(q.answer));
      final meanings = q.options.map((k) => byKey[k]!.english).toSet();
      expect(meanings, hasLength(4), reason: 'only one option may mean the answer');
    }
    // Survives a round trip through the database JSON.
    final back = DuelQuestion.fromJson(qs.first.toJson());
    expect(back.answer, qs.first.answer);
    expect(back.options, qs.first.options);
  });

  test('outcome: higher score wins, then faster time, else draw', () {
    expect(_duel([_player('me', score: 900)]).outcomeFor('me'), DuelOutcome.waiting);
    expect(_duel([_player('me', score: 900), _player('them')]).outcomeFor('me'), DuelOutcome.waiting);
    expect(
      _duel([_player('me', score: 900, time: 50), _player('them', score: 800, time: 10)]).outcomeFor('me'),
      DuelOutcome.won,
    );
    expect(
      _duel([_player('me', score: 800, time: 10), _player('them', score: 900, time: 50)]).outcomeFor('me'),
      DuelOutcome.lost,
    );
    expect(
      _duel([_player('me', score: 900, time: 20), _player('them', score: 900, time: 30)]).outcomeFor('me'),
      DuelOutcome.won,
    );
    expect(
      _duel([_player('me', score: 900, time: 20), _player('them', score: 900, time: 20)]).outcomeFor('me'),
      DuelOutcome.draw,
    );
  });

  test('memory duels: fewer moves win', () {
    expect(
      _duel([
        _player('me', score: 18, time: 50),
        _player('them', score: 22, time: 10),
      ], game: DuelGame.memory).outcomeFor('me'),
      DuelOutcome.won,
    );
    expect(
      _duel([
        _player('me', score: 25, time: 10),
        _player('them', score: 22, time: 50),
      ], game: DuelGame.memory).outcomeFor('me'),
      DuelOutcome.lost,
    );
  });

  test('memory board: 8 pairs, each sign once as picture and once as meaning', () async {
    final signs = await SignRepository.instance.byMode(SignMode.number);
    final cards = await DuelService.makeMemoryCards(signs, random: Random(2));
    expect(cards, hasLength(DuelService.memoryPairs * 2));
    final bySign = <String, List<bool>>{};
    for (final c in cards) {
      bySign.putIfAbsent(c.sign, () => []).add(c.picture);
    }
    expect(bySign, hasLength(DuelService.memoryPairs));
    for (final sides in bySign.values) {
      expect(sides..sort((a, b) => a ? 1 : -1), [false, true]);
    }
  });

  test('speed run words: 10 readable words, short first', () {
    final words = DuelService.makeSpeedWords(SpeedRunWords.defaults, {
      for (final c in 'ABCDEFGHIKLMNOPQRSTUVWXY'.split('')) c,
    }, random: Random(4));
    expect(words, hasLength(DuelService.speedRunWords));
    expect(words.every((w) => !w.word.contains(RegExp('[JZ]'))), isTrue);
    for (var i = 1; i < words.length; i++) {
      expect(words[i].length.index, greaterThanOrEqualTo(words[i - 1].length.index));
    }
  });

  testWidgets('play all ten questions; without internet it offers to retry saving', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final onError = FlutterError.onError;
    FlutterError.onError = (d) => d.exceptionAsString().contains('overflowed') ? null : onError?.call(d);
    addTearDown(() => FlutterError.onError = onError);

    final signs = await tester.runAsync(() => SignRepository.instance.byMode(SignMode.alphabet));
    final questions = (await tester.runAsync(() => DuelService.makeQuestions(signs!, random: Random(1))))!;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DuelPlayScreen(duel: _duel([_player('me')], questions: questions)),
      ),
    );
    // Signs were loaded outside the fake clock; let that future finish.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    Future<void> wait(int ms) async {
      for (var t = 0; t < ms; t += 100) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await wait(3000); // countdown
    expect(find.text('What does this sign mean?'), findsOneWidget);
    final byKey = {for (final s in signs!) s.key: s};
    for (final (i, q) in questions.indexed) {
      // Answer the even ones right, let the odd ones time out.
      if (i.isEven) {
        await tester.tap(find.text(byKey[q.answer]!.label).last);
        await wait(1300);
      } else {
        await wait(DuelService.questionTime.inMilliseconds + 1400);
      }
    }
    await wait(500);
    // No Supabase in tests, so saving fails and the retry screen shows.
    expect(find.text('Try again'), findsOneWidget);
  });
}
