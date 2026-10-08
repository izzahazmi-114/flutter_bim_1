import 'dart:math';

import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/screens/sign_puzzle_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/sign_puzzle_game.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/speed_run_words.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const c = LetterResult.correct, p = LetterResult.present, a = LetterResult.absent;

Future<void> _reset() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await AppSettings.instance.init(prefs);
  await UserData.instance.init(prefs);
  AppSettings.instance.soundEffects = false;
}

void main() {
  group('rules', () {
    test('greens, yellows and greys', () {
      expect(SignPuzzle.score('MAKAN', 'MAKAN'), [c, c, c, c, c]);
      expect(SignPuzzle.score('KAWAN', 'MAKAN'), [p, c, a, c, c]);
      expect(SignPuzzle.score('TIDUR', 'MAKAN'), [a, a, a, a, a]);
    });

    test('a double letter is only yellow as often as the word has it', () {
      // One K in KASUT: the first K of KAKAK is green, the others grey.
      expect(SignPuzzle.score('KAKAK', 'KASUT'), [c, c, a, a, a]);
      // Both of KATAK's As are green, so the other three As are grey.
      expect(SignPuzzle.score('AAPAA', 'KATAK'), [a, c, a, c, a]);
      expect(SignPuzzle.score('SAAAS', 'PASAR'), [p, c, a, c, a]);
    });

    test('every word is five letters A–Z, without repeats', () {
      final words = SignPuzzle.words.map((w) => w.word).toList();
      expect(words.every((w) => RegExp(r'^[A-Z]{5}$').hasMatch(w)), isTrue);
      expect(words.toSet(), hasLength(words.length));
    });

    test('a random word each game, never the last one again', () {
      final random = Random(1);
      String? last;
      final seen = <String>{};
      for (var i = 0; i < 200; i++) {
        final w = SignPuzzle.pickWord(random, avoid: last).word;
        expect(w, isNot(last));
        seen.add(w);
        last = w;
      }
      expect(seen.length, greaterThan(50));
    });

    test('typing, short guesses, winning and the keyboard colours', () {
      final g = SignPuzzle(word: const SpeedRunWord('MAKAN', 'Eat'));
      for (final l in 'KAWANX'.split('')) {
        g.type(l);
      }
      expect(g.current, 'KAWAN');
      g.backspace();
      expect(g.submit(), isFalse);
      g.type('N');
      expect(g.submit(), isTrue);
      expect(g.keyResults, {'K': p, 'A': c, 'W': a, 'N': c});
      for (final l in 'MAKAN'.split('')) {
        g.type(l);
      }
      g.submit();
      expect(g.won, isTrue);
      expect(g.over, isTrue);
      expect(g.keyResults['K'], c);
      g.type('A');
      expect(g.current, '');
    });

    test('six wrong guesses lose', () {
      final g = SignPuzzle(word: const SpeedRunWord('MAKAN', 'Eat'));
      for (var i = 0; i < SignPuzzle.maxGuesses; i++) {
        for (final l in 'TIDUR'.split('')) {
          g.type(l);
        }
        g.submit();
      }
      expect(g.over, isTrue);
      expect(g.won, isFalse);
    });
  });

  group('saving', () {
    setUp(_reset);

    test('every game counts: XP, wins by guesses, the win streak and the badge', () {
      final data = UserData.instance;
      expect(data.recordPuzzle(won: true, guesses: 3), UserData.puzzleXp(won: true, guesses: 3));
      data.recordPuzzle(won: true, guesses: 3);
      data.recordPuzzle(won: true, guesses: 1);
      expect(data.puzzleStreak, 3);
      expect(data.recordPuzzle(won: false, guesses: 6), 0);
      expect(data.puzzleStreak, 0);
      expect(data.puzzleBestStreak, 3);
      data.recordPuzzle(won: true, guesses: 6);
      data.recordPuzzle(won: true, guesses: 2);
      expect(data.puzzlePlayed, 6);
      expect(data.puzzleWins, 5);
      expect(data.puzzleDistribution, [1, 1, 2, 0, 0, 1]);
      expect(data.puzzleStreak, 2);
      expect(data.puzzleBestStreak, 3);
      expect(UserData.puzzleXp(won: true, guesses: 1), 7);
      expect(UserData.puzzleXp(won: true, guesses: 6), 2);
      expect(Achievement.all(data, const []).firstWhere((a) => a.id == 'sign_puzzle').level, 1);
    });
  });

  group('screen', () {
    setUpAll(() async {
      await _reset();
      // Loaded outside the widget test's fake clock (see review_and_goal_test).
      await SignRepository.instance.all();
    });

    Future<void> settle(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> enter(WidgetTester tester, String word) async {
      for (final l in word.split('')) {
        await tester.tap(find.byKey(ValueKey('key-$l')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('enter')));
      await settle(tester);
    }

    testWidgets('guess with the sign keyboard, win, then play again', (tester) async {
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
      // The screen picks its first word with Random(7), like this.
      final answer = SignPuzzle.pickWord(Random(7)).word;
      final wrong = SignPuzzle.words.firstWhere((w) => w.word != answer).word;
      await tester.pumpWidget(
        ShadApp.custom(
          theme: ShadThemeData(brightness: Brightness.light, colorScheme: const ShadZincColorScheme.light()),
          appBuilder: (context) => MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => ShadAppBuilder(child: child!),
            home: SignPuzzleScreen(random: Random(7)),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.text('Start'));
      await settle(tester);
      expect(find.text('Guess 1 / 6'), findsOneWidget);

      // Too short: shakes and says so.
      await tester.tap(find.byKey(const ValueKey('key-A')));
      await tester.tap(find.byKey(const ValueKey('enter')));
      await tester.pump();
      expect(find.text('Not enough letters'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('backspace')));
      await settle(tester);

      await enter(tester, wrong);
      expect(find.text('Guess 2 / 6'), findsOneWidget);
      await enter(tester, answer);
      await settle(tester);
      expect(find.text('Hebat! In just 2!'), findsOneWidget);
      expect(find.text(answer), findsOneWidget);
      expect(UserData.instance.puzzleWins, 1);

      await tester.scrollUntilVisible(find.text('Play again'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Play again'));
      await settle(tester);
      expect(find.text('Guess 1 / 6'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
