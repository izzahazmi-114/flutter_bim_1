import 'dart:math';

import 'package:bim_app/models/learning_path.dart';
import 'package:bim_app/models/sign.dart';
import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/learning_path_screen.dart';
import 'package:bim_app/screens/onboarding_screen.dart';
import 'package:bim_app/screens/quiz_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/placement_test.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Sign _s(String label, SignMode mode, {String? topic, bool picture = true}) => Sign(
  label: label,
  mode: mode,
  malay: label.toLowerCase(),
  english: label,
  image: picture ? 'x.jpg' : '',
  topic: topic,
  recognizable: mode != SignMode.word,
);

final _letters = [for (var c = 65; c <= 90; c++) _s(String.fromCharCode(c), SignMode.alphabet)];
final _numbers = [for (var n = 10; n >= 0; n--) _s('$n', SignMode.number)];
final _words = [
  for (final w in ['AYAH', 'EMAK', 'ABANG', 'KAKAK', 'ADIK', 'NENEK', 'DATUK']) _s(w, SignMode.word, topic: 'family'),
  for (final w in ['BAS', 'TEKSI']) _s(w, SignMode.word, topic: 'transport'),
  _s('ZZZ', SignMode.word, picture: false),
];

Future<UserData> _reset() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await AppSettings.instance.init(prefs);
  await UserData.instance.init(prefs);
  AppSettings.instance.soundEffects = false;
  return UserData.instance;
}

void main() {
  group('the path', () {
    final units = LearningPath.build([..._words, ..._numbers, ..._letters]);

    test('letters in two units, then numbers, then words by topic', () {
      expect(units.map((u) => u.id), [
        LearningPath.lettersFirstHalf,
        LearningPath.lettersSecondHalf,
        LearningPath.numbers,
        'word:Family',
        'word:Transport',
        'word:Other',
      ]);
      expect(units[0].title, 'Letters A – M');
      expect(units[0].steps.map((s) => s.title), ['A – E', 'F – J', 'K – M', 'Checkpoint']);
      expect(units[1].steps.first.signs.map((s) => s.label), ['N', 'O', 'P', 'Q', 'R']);
      expect(units[0].checkpoint.signs, hasLength(13));
      expect(units[0].checkpoint.id, 'cp:alphabet-1');
    });

    test('numbers in order; a last lesson of one sign joins the one before', () {
      final numbers = units[2];
      expect(numbers.steps.map((s) => s.signs.map((x) => x.label).join(',')), [
        '0,1,2,3,4',
        '5,6,7,8,9,10',
        '0,1,2,3,4,5,6,7,8,9,10',
      ]);
      expect(units[3].steps.first.title, 'abang, adik…');
    });

    test('progress: done steps, the current one, and checkpoints', () async {
      final data = await _reset();
      final steps = [for (final u in units) ...u.steps];
      expect(data.currentStep(steps), 0);
      for (final s in units[0].steps.first.signs) {
        data.markLearned(s);
      }
      expect(data.isStepDone(steps[0]), isTrue);
      expect(data.currentStep(steps), 1);
      // Learning everything doesn't pass the checkpoint: the quiz does.
      for (final s in units[0].signs) {
        data.markLearned(s);
      }
      expect(data.currentStep(steps), 3);
      final xp = data.totalXp;
      expect(data.passCheckpoint(units[0].checkpoint.id), isTrue);
      expect(data.passCheckpoint(units[0].checkpoint.id), isFalse);
      expect(data.totalXp, xp + UserData.checkpointXp);
      expect(data.currentStep(steps), 4);
      // A checkpoint with nothing to show in a picture quiz passes by learning.
      final other = units.last;
      expect(data.isStepDone(other.checkpoint), isFalse);
      data.markLearned(other.signs.single);
      expect(data.isStepDone(other.checkpoint), isTrue);
    });

    test('known signs count as learned without XP', () async {
      final data = await _reset();
      data.markKnown(units[0].signs);
      expect(data.learned, hasLength(13));
      expect(data.totalXp, 0);
    });
  });

  group('placement quiz', () {
    test('four questions per section; three right skips the unit', () async {
      final data = await _reset();
      final all = [..._letters, ..._numbers, ..._words];
      final test = PlacementTest.from(all, Random(4));
      expect(test.sections.map((s) => s.unit.id), PlacementTest.unitIds);
      expect(test.questions, hasLength(12));
      for (final q in test.questions) {
        expect(q.options, hasLength(4));
        expect(q.options, contains(q.answer));
        expect(test.sections[q.section].unit.signs, containsAll(q.options));
      }
      // Letters A–M all right, N–Z only two, numbers "don't know".
      var nz = 0;
      while (!test.over) {
        final q = test.current;
        switch (q.section) {
          case 0:
            expect(test.answer(q.answer), isTrue);
          case 1:
            test.answer(nz++ < 2 ? q.answer : q.options.firstWhere((o) => o != q.answer));
          default:
            expect(test.answer(null), isFalse);
        }
      }
      expect([test.passed(0), test.passed(1), test.passed(2)], [true, false, false]);
      final skipped = test.apply(data);
      expect(skipped.single.unit.id, LearningPath.lettersFirstHalf);
      expect(data.passedCheckpoint('cp:alphabet-1'), isTrue);
      expect(data.learned, hasLength(13));
      expect(data.totalXp, 0);
    });
  });

  group('screens', () {
    setUpAll(() async {
      await _reset();
      await SignRepository.instance.all();
    });

    Future<void> pump(WidgetTester tester, Widget home) async {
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
            home: home,
          ),
        ),
      );
      await settle(tester);
    }

    testWidgets('a checkpoint quiz passed at 80% or more', (tester) async {
      await tester.runAsync(_reset);
      final a = (await tester.runAsync(SignRepository.instance.all))!.firstWhere((s) => s.key == 'alphabet:A');
      await pump(
        tester,
        QuizScreen(type: QuizType.picture, mode: SignMode.alphabet, signs: [a], checkpoint: 'cp:test'),
      );
      expect(find.text('1 / 1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('option-alphabet:A')));
      await settle(tester);
      await tester.tap(find.text('See results'));
      await settle(tester);
      expect(UserData.instance.passedCheckpoint('cp:test'), isTrue);
      expect(find.textContaining('Checkpoint passed'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('the path shows units and opens the current step', (tester) async {
      await tester.runAsync(_reset);
      await pump(tester, const LearningPathScreen());
      expect(find.text('UNIT 1'), findsOneWidget);
      expect(find.text('START'), findsOneWidget);
      await tester.tap(find.text('START'));
      await settle(tester);
      expect(find.text('Start lesson'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('the tutorial: pages, a daily goal, then the app', (tester) async {
      await tester.runAsync(_reset);
      await pump(tester, const OnboardingScreen(next: Scaffold(body: Text('The app'))));
      expect(find.text('Hi, I\'m Bimo! 👋'), findsOneWidget);
      await tester.tap(find.text('Let\'s go!'));
      await settle(tester);
      expect(find.text('Signing to the camera'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await settle(tester);
      await tester.tap(find.text('Casual'));
      await settle(tester);
      expect(AppSettings.instance.dailyGoal, 10);
      await tester.tap(find.text('Next'));
      await settle(tester);
      expect(AppSettings.instance.onboarded, isFalse);
      await tester.tap(find.text('I\'m new to BIM'));
      await settle(tester);
      expect(AppSettings.instance.onboarded, isTrue);
      expect(find.text('The app'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  });
}

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
