import 'dart:math';

import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/models/sign.dart';
import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/sign_sort_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/sign_sort_game.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Sign _word(String label, String topic, {bool picture = true}) => Sign(
  label: label,
  mode: SignMode.word,
  malay: label.toLowerCase(),
  english: label,
  image: picture ? 'assets/$label.jpg' : '',
  topic: topic,
  recognizable: false,
);

final _signs = [
  for (final w in ['AYAH', 'EMAK', 'ABANG']) _word(w, 'Family'),
  for (final w in ['BAS', 'KERETA', 'TEKSI']) _word(w, 'Transport'),
  for (final w in ['HUJAN', 'PANAS']) _word(w, 'Weather'),
  _word('NASI', 'Food'),
  _word('NOPIC', 'Food', picture: false),
  for (final l in ['A', 'B', 'C']) Sign(label: l, mode: SignMode.alphabet, malay: l, english: l, image: 'x.jpg'),
];

/// The bin [game]'s current card belongs in.
int _rightBin(SignSortGame game) => game.bins.indexOf(game.card.topicTitle);

void main() {
  group('deck', () {
    test('up to three topics with two pictured word signs each', () {
      final deck = SignSortGame.makeDeck(_signs, Random(3));
      expect(deck, hasLength(3));
      expect(deck.keys, everyElement(isIn(['Family', 'Transport', 'Weather'])));
      for (final MapEntry(:key, :value) in deck.entries) {
        expect(value.every((s) => s.mode == SignMode.word && s.hasPicture && s.topicTitle == key), isTrue);
      }
    });

    test('topics that are too alike are never together', () {
      final signs = [
        for (final w in ['AIR', 'BOLA']) _word(w, 'Things'),
        for (final w in ['NASI', 'ROTI']) _word(w, 'Food'),
        for (final w in ['BAS', 'TEKSI']) _word(w, 'Transport'),
      ];
      for (var seed = 0; seed < 20; seed++) {
        final keys = SignSortGame.makeDeck(signs, Random(seed)).keys.toSet();
        expect(keys.containsAll({'Things', 'Food'}), isFalse);
        expect(keys, contains('Transport'));
      }
    });

    test('no deck without two topics', () {
      expect(SignSortGame.makeDeck([_word('BAS', 'Transport'), _word('TEKSI', 'Transport')], Random(1)), isEmpty);
    });
  });

  group('play', () {
    SignSortGame game({bool expert = false}) =>
        SignSortGame(deck: SignSortGame.makeDeck(_signs, Random(3)), random: Random(5), expert: expert);

    test('cards come from the open bins, never the same twice running', () {
      final g = game();
      Sign? previous;
      for (var i = 0; i < 30; i++) {
        expect(g.bins.take(g.activeBins), contains(g.card.topicTitle));
        expect(g.card.label, isNot(previous?.label));
        previous = g.card;
        g.sort(_rightBin(g));
      }
    });

    test('right sorts score 10, double from five in a row; wrong costs a life', () {
      final g = game();
      for (var i = 0; i < 4; i++) {
        expect(g.sort(_rightBin(g)), isTrue);
      }
      expect(g.score, 40);
      g.sort(_rightBin(g));
      expect(g.score, 60);
      expect(g.streak, 5);
      final wrong = _rightBin(g) == 0 ? 1 : 0;
      expect(g.sort(wrong), isFalse);
      expect(g.livesLeft, SignSortGame.lives - 1);
      expect(g.streak, 0);
      expect(g.bestStreak, 5);
      expect(g.score, 60);
      expect(g.history.last.bin, wrong);
    });

    test('expert doubles the points', () {
      final g = game(expert: true);
      g.sort(_rightBin(g));
      expect(g.score, 20);
    });

    test('the third bin opens after enough right sorts; closed bins do nothing', () {
      final g = game();
      expect(g.activeBins, 2);
      expect(g.sort(2), isNull);
      for (var i = 0; i < SignSortGame.thirdBinAfter; i++) {
        g.sort(_rightBin(g));
      }
      expect(g.activeBins, 3);
      expect(g.thirdBinAt, isNotNull);
    });

    test('cards fall faster, and a landed card is a miss', () {
      final g = game();
      expect(g.fallSeconds, SignSortGame.startFallSeconds);
      g.sort(_rightBin(g));
      expect(g.fallSeconds, lessThan(SignSortGame.startFallSeconds));
      final card = g.card;
      g.update(g.fallSeconds / 2);
      expect(g.y, closeTo(0.5, 1e-9));
      g.update(g.fallSeconds);
      expect(g.history.last.sign, card);
      expect(g.history.last.missed, isTrue);
      expect(g.livesLeft, SignSortGame.lives - 1);
      expect(g.y, 0);
    });

    test('the game ends when the lives run out', () {
      final g = game();
      for (var i = 0; i < SignSortGame.lives; i++) {
        g.update(SignSortGame.startFallSeconds + 1);
      }
      expect(g.over, isTrue);
      expect(g.sort(0), isNull);
      expect(g.sorted, SignSortGame.lives);
    });
  });

  group('saving', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppSettings.instance.init(prefs);
      await UserData.instance.init(prefs);
    });

    test('best score, XP and the Tidy Sorter badge', () {
      final data = UserData.instance;
      expect(data.recordSignSort(score: 300, correct: 20), isTrue);
      expect(data.recordSignSort(score: 100, correct: 8), isFalse);
      expect(data.signSortBestScore, 300);
      expect(data.stat('signSortCorrect'), 28);
      expect(data.xpToday, UserData.xpDailyVisit + UserData.signSortXp(20) + UserData.signSortXp(8));
      expect(Achievement.all(data, const []).firstWhere((a) => a.id == 'sign_sort').level, 1);
    });
  });

  group('screen', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppSettings.instance.init(prefs);
      await UserData.instance.init(prefs);
      // No audio plugin in tests.
      AppSettings.instance.soundEffects = false;
      // Loaded outside the widget test's fake clock (see review_and_goal_test).
      await SignRepository.instance.all();
    });

    testWidgets('sort by tapping bins until the lives run out', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        // The test font draws wide boxes; ignore only overflow by a few pixels.
        if (details.exceptionAsString().contains('overflowed')) return;
        onError?.call(details);
      };
      addTearDown(() => FlutterError.onError = onError);
      await tester.pumpWidget(
        ShadApp.custom(
          theme: ShadThemeData(brightness: Brightness.light, colorScheme: const ShadZincColorScheme.light()),
          appBuilder: (context) => MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => ShadAppBuilder(child: child!),
            home: SignSortScreen(random: Random(1)),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(find.byKey(const ValueKey('bin0')), findsOneWidget);
      expect(find.byKey(const ValueKey('bin1')), findsOneWidget);

      // Tap the left bin until the game ends (at least three must be wrong
      // or land); a few frames between taps keep the clock moving.
      for (var i = 0; i < 200 && find.byKey(const ValueKey('bin0')).evaluate().isNotEmpty; i++) {
        await tester.tap(find.byKey(const ValueKey('bin0')));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('sorted'), findsOneWidget);
      expect(UserData.instance.stat('signSortGames'), 1);
      await tester.scrollUntilVisible(find.text('Play again'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Play again'), findsOneWidget);
    });
  });
}
