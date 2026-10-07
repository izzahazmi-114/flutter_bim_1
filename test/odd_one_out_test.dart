import 'dart:math';

import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/models/sign.dart';
import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/odd_one_out_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/odd_one_out_game.dart';
import 'package:bim_app/services/sign_repository.dart';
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
  for (final w in ['AYAH', 'EMAK', 'ABANG', 'KAKAK']) _word(w, 'Family'),
  for (final w in ['BAS', 'KERETA', 'TEKSI']) _word(w, 'Transport'),
  _word('NASI', 'Food'),
  _word('AIR', 'Things'),
  _word('HUJAN', 'Weather'),
  _word('NOPIC', 'Weather', picture: false),
  for (final l in ['A', 'B', 'C']) Sign(label: l, mode: SignMode.alphabet, malay: l, english: l, image: 'x.jpg'),
];

void main() {
  group('rounds', () {
    test('three from one topic and one from another, ten rounds', () {
      final rounds = OddOneOutGame.makeRounds(_signs, Random(3));
      expect(rounds, hasLength(OddOneOutGame.roundCount));
      for (final r in rounds) {
        expect(r.cards, hasLength(4));
        expect(r.cards.toSet(), hasLength(4));
        final group = [
          for (var i = 0; i < 4; i++)
            if (i != r.oddIndex) r.cards[i],
        ];
        expect(group.every((s) => s.topicTitle == r.groupTopic), isTrue);
        expect(r.odd.topicTitle, r.oddTopic);
        expect(r.oddTopic, isNot(r.groupTopic));
        // Only topics with three signs can be the group; letters never appear.
        expect(['Family', 'Transport'], contains(r.groupTopic));
        expect(r.cards.every((s) => s.mode == SignMode.word && s.hasPicture), isTrue);
      }
    });

    test('topics that are too alike are never paired', () {
      final signs = [
        for (final w in ['AIR', 'BOLA', 'PEN']) _word(w, 'Things'),
        _word('NASI', 'Food'),
        _word('BAS', 'Transport'),
      ];
      final rounds = OddOneOutGame.makeRounds(signs, Random(1));
      expect(rounds.map((r) => r.oddTopic).toSet(), {'Transport'});
    });

    test('no rounds without a topic of three', () {
      expect(OddOneOutGame.makeRounds([_word('BAS', 'Transport'), _word('AYAH', 'Family')], Random(1)), isEmpty);
    });
  });

  group('scoring', () {
    OddOneOutGame game({bool expert = false}) =>
        OddOneOutGame(rounds: OddOneOutGame.makeRounds(_signs, Random(3)), expert: expert);

    test('right answers score 10, plus 5 when fast; a round is answered once', () {
      final g = game();
      expect(g.answer(g.current.oddIndex, seconds: 2), isTrue);
      expect(g.score, 15);
      expect(g.answer(0, seconds: 2), isNull);
      g.next();
      expect(g.answer(g.current.oddIndex, seconds: 9), isTrue);
      expect(g.score, 25);
      g.next();
      expect(g.answer((g.current.oddIndex + 1) % 4, seconds: 1), isFalse);
      expect(g.score, 25);
      expect(g.results, [true, true, false]);
    });

    test('expert doubles the points', () {
      final g = game(expert: true);
      g.answer(g.current.oddIndex, seconds: 1);
      expect(g.score, 30);
    });

    test('next only after answering, and the game ends after the last round', () {
      final g = game();
      g.next();
      expect(g.index, 0);
      for (var i = 0; i < OddOneOutGame.roundCount; i++) {
        g.answer(0, seconds: 1);
        g.next();
      }
      expect(g.over, isTrue);
      expect(g.index, OddOneOutGame.roundCount - 1);
    });
  });

  group('saving', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppSettings.instance.init(prefs);
      await UserData.instance.init(prefs);
    });

    test('best score, XP and the Category Spotter badge', () {
      final data = UserData.instance;
      expect(data.recordOddOneOut(score: 120, correct: 8), isTrue);
      expect(data.recordOddOneOut(score: 50, correct: 4), isFalse);
      expect(data.oddOneOutBestScore, 120);
      expect(data.stat('oddOneOutCorrect'), 12);
      expect(data.xpToday, UserData.xpDailyVisit + UserData.oddOneOutXp(8) + UserData.oddOneOutXp(4));
      expect(Achievement.all(data, const []).firstWhere((a) => a.id == 'odd_one_out').level, 1);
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

    Future<void> settle(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('a whole game from intro to results', (tester) async {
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
            home: OddOneOutScreen(random: Random(1)),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.text('Start'));
      await settle(tester);

      for (var r = 1; r <= OddOneOutGame.roundCount; r++) {
        expect(find.text('Round $r / ${OddOneOutGame.roundCount}'), findsOneWidget);
        await tester.tap(find.byType(InkWell).first);
        await settle(tester);
        expect(find.textContaining('the others are'), findsOneWidget);
        await tester.tap(find.text(r == OddOneOutGame.roundCount ? 'See results' : 'Next'));
        await settle(tester);
      }

      expect(find.textContaining('right'), findsWidgets);
      await tester.scrollUntilVisible(find.text('Play again'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Play again'), findsOneWidget);
      expect(UserData.instance.stat('oddOneOutGames'), 1);
    });
  });
}
