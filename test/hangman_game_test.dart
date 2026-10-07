import 'dart:math';

import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/screens/sign_hangman_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/hangman_game.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/speed_run_words.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

HangmanGame _game(List<String> words) => HangmanGame(words: [for (final w in words) SpeedRunWord(w, 'meaning')]);

void main() {
  group('rules', () {
    test('right letters fill in every place they appear', () {
      final g = _game(['MAKAN']);
      expect(g.sign('A'), Guess.right);
      expect(g.revealed, [null, 'A', null, 'A', null]);
      expect(g.balloonsLeft, HangmanGame.balloons);
    });

    test('wrong letters pop a balloon; repeats are free', () {
      final g = _game(['MAKAN']);
      expect(g.sign('B'), Guess.wrong);
      expect(g.balloonsLeft, HangmanGame.balloons - 1);
      g.sign(null);
      expect(g.sign('B'), Guess.repeat);
      expect(g.balloonsLeft, HangmanGame.balloons - 1);
      expect(g.wrong, ['B']);
    });

    test('one long hold counts once', () {
      final g = _game(['MAKAN']);
      expect(g.sign('B'), Guess.wrong);
      expect(g.sign('B'), isNull); // same stable letter again, hand not moved
      expect(g.balloonsLeft, HangmanGame.balloons - 1);
    });

    test('solving scores 10 plus 5 per balloon left', () {
      final g = _game(['API', 'IBU']);
      for (final l in ['X', 'A', 'P', 'I']) {
        g.sign(l);
        g.sign(null);
      }
      expect(g.solved, isTrue);
      expect(g.score, 10 + 5 * (HangmanGame.balloons - 1));
      expect(g.results, [true]);
      // Signing after the word is over does nothing.
      expect(g.sign('Q'), isNull);
    });

    test('running out of balloons loses the word; the round goes on', () {
      final g = _game(['API', 'IBU']);
      for (final l in ['B', 'C', 'D', 'E', 'F', 'G']) {
        g.sign(l);
        g.sign(null);
      }
      expect(g.lost, isTrue);
      expect(g.results, [false]);
      expect(g.over, isFalse);
      g.next();
      expect(g.word, 'IBU');
      expect(g.tried, isEmpty);
      expect(g.balloonsLeft, HangmanGame.balloons);
    });

    test('giving up loses the word and finishes the round on the last one', () {
      final g = _game(['API']);
      g.giveUp();
      expect(g.lost, isTrue);
      expect(g.over, isTrue);
      expect(g.score, 0);
    });

    test('a round uses spellable words of 3–8 letters, shortest first', () {
      const words = [
        SpeedRunWord('API'),
        SpeedRunWord('HUJAN'), // J can't be recognised
        SpeedRunWord('BA'), // too short
        SpeedRunWord('PERPUSTAKAAN'), // too long
        SpeedRunWord('MAKAN'),
        SpeedRunWord('AYAH'),
      ];
      final letters = 'ABCDEFGHIKLMNOPQRSTUVWXY'.split('').toSet();
      final round = HangmanGame.pickRound(words, letters, Random(1));
      expect(round.map((w) => w.word), ['API', 'AYAH', 'MAKAN']);
      // The built-in list has enough for a full round.
      expect(HangmanGame.pickRound(SpeedRunWords.defaults, letters, Random(1)), hasLength(HangmanGame.roundSize));
    });
  });

  group('saving', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppSettings.instance.init(prefs);
      await UserData.instance.init(prefs);
    });

    test('best score, XP and the Word Detective badge', () {
      final data = UserData.instance;
      expect(data.recordHangman(score: 80, solved: 3), isTrue);
      expect(data.recordHangman(score: 40, solved: 1), isFalse);
      expect(data.hangmanBestScore, 80);
      expect(data.stat('hangmanWords'), 4);
      expect(data.stat('hangmanGames'), 2);
      expect(data.xpToday, UserData.xpDailyVisit + UserData.hangmanXp(3) + UserData.hangmanXp(1));
      final badge = Achievement.all(data, const []).firstWhere((a) => a.id == 'hangman');
      expect(badge.level, 1);
    });
  });

  group('screen', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppSettings.instance.init(prefs);
      await UserData.instance.init(prefs);
      // Loaded outside the widget test's fake clock (see review_and_goal_test).
      await SignRepository.instance.all();
      await SpeedRunWords.instance.all();
    });

    testWidgets('intro shows the rules and Bimo with balloons', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ShadApp.custom(
          theme: ShadThemeData(brightness: Brightness.light, colorScheme: const ShadZincColorScheme.light()),
          appBuilder: (context) => MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => ShadAppBuilder(child: child!),
            home: const SignHangmanScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('🎈 Sign Hangman'), findsOneWidget);
      expect(find.textContaining('pops one of Bimo'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
    });
  });
}
