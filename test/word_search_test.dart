import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/models/sign.dart';
import 'package:bim_app/screens/word_search_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/services/word_search_game.dart';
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

void main() {
  group('puzzle', () {
    test('five words hidden where their placements say, in readable directions', () {
      for (var seed = 0; seed < 20; seed++) {
        final g = WordSearchGame.generate(_signs, Random(seed));
        expect(g.placements, hasLength(WordSearchGame.wordCount), reason: 'seed $seed');
        expect(g.grid, hasLength(WordSearchGame.size));
        expect(g.grid.every((r) => r.length == WordSearchGame.size), isTrue);
        expect(g.placements.map((p) => p.word).toSet(), hasLength(WordSearchGame.wordCount));
        for (final p in g.placements) {
          expect(p.cells.map((c) => g.grid[c.row][c.col]).join(), p.word, reason: 'seed $seed');
          expect([(0, 1), (1, 0), (1, 1)], contains((p.dRow, p.dCol)));
          expect(WordSearchGame.candidates(_signs), contains(p.sign));
        }
      }
    });

    test('candidates are single words of 3–7 letters with a picture', () {
      final words = WordSearchGame.candidates(_signs);
      expect(words, isNotEmpty);
      for (final s in words) {
        expect(s.label, matches(RegExp(r'^[A-Z]{3,7}$')));
        expect(s.hasPicture, isTrue);
      }
    });

    test('lines: rows, columns and diagonals only', () {
      expect(WordSearchGame.line((row: 0, col: 0), (row: 0, col: 3)), hasLength(4));
      expect(WordSearchGame.line((row: 3, col: 3), (row: 0, col: 0))!.first, (row: 3, col: 3));
      expect(WordSearchGame.line((row: 0, col: 0), (row: 2, col: 1)), isNull);
    });
  });

  group('rules', () {
    test('select finds a word read either way, once', () {
      final g = WordSearchGame.generate(_signs, Random(1));
      final p = g.placements.first;
      expect(g.select(p.cells.first, p.cells.last), p);
      expect(g.found, {p.word});
      expect(g.select(p.cells.first, p.cells.last), isNull); // already found
      final q = g.placements[1];
      expect(g.select(q.cells.last, q.cells.first), q); // backwards
    });

    test('a wrong selection finds nothing', () {
      final g = WordSearchGame.generate(_signs, Random(1));
      final p = g.placements.first;
      expect(g.select(p.cells.first, p.cells[p.cells.length - 2]), isNull);
      expect(g.found, isEmpty);
    });

    test('score: 20 a word, −10 a hint, time bonus when done', () {
      final g = WordSearchGame.generate(_signs, Random(1));
      g.hint(g.placements[0]);
      g.hint(g.placements[0]); // same clue again: free
      expect(g.hinted, hasLength(1));
      for (final p in g.placements) {
        g.select(p.cells.first, p.cells.last);
      }
      expect(g.done, isTrue);
      expect(g.score(seconds: 30), 5 * 20 - 10 + 90);
      expect(g.score(seconds: 100), 5 * 20 - 10 + 50);
      expect(g.score(seconds: 500), 5 * 20 - 10);
    });
  });

  group('saving', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppSettings.instance.init(prefs);
      await UserData.instance.init(prefs);
    });

    test('best score, XP and the Word Hunter badge', () {
      final data = UserData.instance;
      expect(data.recordWordSearch(score: 150, found: 5, finished: true), isTrue);
      expect(data.recordWordSearch(score: 40, found: 2, finished: false), isFalse);
      expect(data.wordSearchBestScore, 150);
      expect(data.stat('wordSearchWords'), 7);
      expect(data.xpToday, UserData.xpDailyVisit + (2 * 5 + 5) + 2 * 2);
      expect(Achievement.all(data, const []).firstWhere((a) => a.id == 'word_search').level, 1);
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
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('find every word by tapping its first and last letter', (tester) async {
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
            home: WordSearchScreen(random: Random(4)),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.text('Start'));
      await settle(tester);

      // The same puzzle the screen made (same seed, same signs).
      final signs = await tester.runAsync(SignRepository.instance.all) ?? [];
      final puzzle = WordSearchGame.generate(signs, Random(4));
      final grid = find.byKey(const ValueKey('word-search-grid'));

      for (final (i, p) in puzzle.placements.indexed) {
        expect(find.text('Found $i / ${puzzle.placements.length}'), findsOneWidget);
        // The clue panel can change height, so measure the grid each time.
        await tester.ensureVisible(grid);
        await tester.pump();
        final box = tester.getRect(grid);
        final cell = box.width / WordSearchGame.size;
        Offset at(Cell c) => box.topLeft + Offset((c.col + 0.5) * cell, (c.row + 0.5) * cell);
        await tester.tapAt(at(p.cells.first));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tapAt(at(p.cells.last));
        await settle(tester);
      }
      expect(find.text('Hebat! All words found 🎉'), findsOneWidget);
      expect(UserData.instance.stat('wordSearchWords'), puzzle.placements.length);
    });
  });
}
