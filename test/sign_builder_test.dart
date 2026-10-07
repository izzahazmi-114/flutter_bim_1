import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/models/sign.dart';
import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/sign_builder_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/sign_builder_game.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The offline dictionary, read straight from the asset file.
final _signs = [
  for (final e in jsonDecode(File('assets/signs/signs.json').readAsStringSync()) as List<dynamic>)
    Sign.fromJson(e as Map<String, dynamic>),
];

SignBuilderGame _game([int seed = 1]) =>
    SignBuilderGame(rounds: SignBuilderGame.makeRounds(SignPhrase.all, _signs, Random(seed)));

/// Places the right signs, in order, using the round's tiles.
void _buildRight(SignBuilderGame g) {
  for (final label in g.current.phrase.labels) {
    g.place(g.current.tiles.indexWhere((t) => t.label == label));
  }
}

void main() {
  group('phrases', () {
    test('every phrase uses only dictionary words, each once', () {
      final words = {
        for (final s in _signs)
          if (s.mode == SignMode.word) s.label,
      };
      for (final p in SignPhrase.all) {
        expect(p.labels.where((l) => !words.contains(l)), isEmpty, reason: p.english);
        expect(p.labels.toSet(), hasLength(p.labels.length), reason: p.english);
      }
    });

    test('rounds: shortest first, an extra tile from round ${SignBuilderGame.extraFromRound + 1}', () {
      final rounds = SignBuilderGame.makeRounds(SignPhrase.all, _signs, Random(2));
      expect(rounds, hasLength(SignBuilderGame.roundCount));
      final lengths = rounds.map((r) => r.answer.length).toList();
      expect(lengths, [...lengths]..sort());
      for (var i = 0; i < rounds.length; i++) {
        final r = rounds[i];
        expect(r.answer.map((s) => s.label), r.phrase.labels);
        expect(r.tiles, hasLength(r.answer.length + (i < SignBuilderGame.extraFromRound ? 0 : 1)));
        expect(r.tiles.toSet().containsAll(r.answer), isTrue);
      }
    });

    test('phrases with a missing sign are skipped', () {
      final rounds = SignBuilderGame.makeRounds(
        const [
          SignPhrase(['SAYA', 'MAKAN', 'NASI'], 'I eat rice'),
          SignPhrase(['SAYA', 'TERBANG'], 'I fly'),
        ],
        _signs,
        Random(1),
      );
      expect(rounds.map((r) => r.phrase.english), ['I eat rice']);
    });
  });

  group('rules', () {
    test('placing, removing and checking a right answer', () {
      final g = _game();
      g.place(0);
      g.place(0); // already placed: ignored
      expect(g.placed, [0]);
      g.remove(0);
      expect(g.placed, isEmpty);
      expect(g.check(), isNull); // not full
      _buildRight(g);
      expect(g.full, isTrue);
      expect(g.check(), BuildCheck.right);
      expect(g.score, 10);
      expect(g.results, [true]);
      g.place(0); // round over: ignored
      expect(g.placed, hasLength(g.current.answer.length));
    });

    test('wrong orders cost a try; points drop; the third miss reveals', () {
      final g = _game();
      void buildWrong() {
        final labels = g.current.phrase.labels.reversed.toList();
        for (final l in labels) {
          g.place(g.current.tiles.indexWhere((t) => t.label == l));
        }
      }

      buildWrong();
      expect(g.check(), BuildCheck.wrong);
      expect(g.placed, isEmpty);
      expect(g.pointsNow, 6);
      buildWrong();
      expect(g.check(), BuildCheck.wrong);
      expect(g.pointsNow, 3);
      buildWrong();
      expect(g.check(), BuildCheck.revealed);
      expect(g.results, [false]);
      expect(g.score, 0);
      g.next();
      expect(g.index, 1);
      expect(g.triesLeft, SignBuilderGame.triesPerRound);
      expect(g.outcome, isNull);
    });
  });

  group('saving', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppSettings.instance.init(prefs);
      await UserData.instance.init(prefs);
    });

    test('best score, XP and the Sentence Maker badge', () {
      final data = UserData.instance;
      expect(data.recordSignBuilder(score: 60, correct: 6), isTrue);
      expect(data.recordSignBuilder(score: 20, correct: 2), isFalse);
      expect(data.signBuilderBestScore, 60);
      expect(data.stat('signBuilderPhrases'), 8);
      expect(data.xpToday, UserData.xpDailyVisit + UserData.signBuilderXp(6) + UserData.signBuilderXp(2));
      expect(Achievement.all(data, const []).firstWhere((a) => a.id == 'sign_builder').level, 1);
    });
  });

  group('screen', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppSettings.instance.init(prefs);
      await UserData.instance.init(prefs);
      AppSettings.instance.soundEffects = false; // no audio plugin in tests
      // Loaded outside the widget test's fake clock (see review_and_goal_test).
      await SignRepository.instance.all();
    });

    Future<void> settle(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('build a phrase by tapping tiles, then finish the game', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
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
            home: SignBuilderScreen(random: Random(1)),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.text('Start'));
      await settle(tester);

      // The same rounds the screen made (same seed, same signs).
      final rounds = SignBuilderGame.makeRounds(
        SignPhrase.all,
        await tester.runAsync(SignRepository.instance.all) ?? [],
        Random(1),
      );
      for (var r = 0; r < rounds.length; r++) {
        expect(find.text('Phrase ${r + 1} / ${rounds.length}'), findsOneWidget);
        // Tap each word's tile in order (tiles show the Malay word).
        for (final sign in rounds[r].answer) {
          final tile = find.text(sign.malay).last;
          await tester.ensureVisible(tile);
          await tester.tap(tile);
          await tester.pump();
        }
        await tester.ensureVisible(find.text('Check'));
        await tester.tap(find.text('Check'));
        await settle(tester);
        expect(find.textContaining('Betul!'), findsOneWidget);
        final next = find.text(r == rounds.length - 1 ? 'See results' : 'Next phrase');
        await tester.ensureVisible(next);
        await tester.tap(next);
        await settle(tester);
      }
      expect(find.textContaining('of ${rounds.length} phrases'), findsOneWidget);
      expect(UserData.instance.signBuilderBestScore, 10 * rounds.length);
    });
  });
}
