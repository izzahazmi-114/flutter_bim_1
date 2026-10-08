import 'dart:convert';

import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/models/sign.dart';
import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/learn_screen.dart';
import 'package:bim_app/screens/quiz_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _a = Sign(label: 'A', mode: SignMode.alphabet, malay: 'A', english: 'A', image: 'assets/a.jpg');
const _b = Sign(label: 'B', mode: SignMode.alphabet, malay: 'B', english: 'B', image: 'assets/b.jpg');

/// Local day [offset] days from today, as UserData stores it.
String _day(int offset) {
  final n = DateTime.now();
  final d = DateTime(n.year, n.month, n.day + offset);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Future<void> _reset([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  await AppSettings.instance.init(prefs);
  await UserData.instance.init(prefs);
}

/// Stored review schedule: sign key -> (box, due day offset).
String _reviews(Map<String, (int, int)> items) => jsonEncode({
  for (final MapEntry(:key, value: (box, due)) in items.entries) key: {'b': box, 'd': _day(due), 't': 1},
});

/// Lets loading and short animations finish. The sign list is loaded outside
/// the test's fake clock, so real async work gets a turn first.
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpPhone(WidgetTester tester, Widget child) async {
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
        home: child,
      ),
    ),
  );
  await _settle(tester);
}

void main() {
  group('review schedule', () {
    setUp(_reset);

    test('a learned sign comes back tomorrow, not today', () {
      final data = UserData.instance;
      data.markLearned(_a);
      expect(data.reviewOf(_a)!.box, 1);
      expect(data.reviewOf(_a)!.due, _day(1));
      expect(data.dueForReview([_a]), isEmpty);
      expect(data.nextReview([_a]), DateTime.parse(_day(1)));
    });

    test('right answers space it out, a wrong one starts over', () async {
      await _reset({
        'reviews': _reviews({_a.key: (1, 0)}),
      });
      final data = UserData.instance;
      expect(data.dueForReview([_a]), [_a]);

      data.recordAnswer(_a, correct: true);
      expect((data.reviewOf(_a)!.box, data.reviewOf(_a)!.due), (2, _day(3)));

      // Not due any more: a right answer in a quiz doesn't skip ahead.
      data.recordAnswer(_a, correct: true);
      expect((data.reviewOf(_a)!.box, data.reviewOf(_a)!.due), (2, _day(3)));

      data.recordAnswer(_a, correct: false);
      expect((data.reviewOf(_a)!.box, data.reviewOf(_a)!.due), (0, _day(0)));
      data.recordAnswer(_a, correct: true);
      expect((data.reviewOf(_a)!.box, data.reviewOf(_a)!.due), (1, _day(1)));
    });

    test('the top box is mastered and stays there', () async {
      await _reset({
        'reviews': _reviews({_a.key: (UserData.reviewDays.length - 1, 0)}),
      });
      final data = UserData.instance;
      data.recordAnswer(_a, correct: true);
      expect(data.reviewOf(_a)!.box, UserData.reviewDays.length - 1);
      expect(data.reviewOf(_a)!.due, _day(UserData.reviewDays.last));
      expect(data.masteredCount([_a, _b]), 1);
    });

    test('most missed and most overdue come first', () async {
      await _reset({
        'reviews': _reviews({_a.key: (2, -1), _b.key: (0, 0)}),
      });
      expect(UserData.instance.dueForReview([_a, _b]), [_b, _a]);
    });

    test('signs without a picture are left out', () async {
      const textOnly = Sign(label: 'X', mode: SignMode.word, malay: 'x', english: 'x', image: '', recognizable: false);
      const moving = Sign(label: 'MAKAN', mode: SignMode.word, malay: 'makan', english: 'eat', image: '');
      await _reset({
        'reviews': _reviews({textOnly.key: (1, 0), moving.key: (1, 0)}),
      });
      expect(UserData.instance.dueForReview([textOnly, moving]), [moving]);
    });

    test('signs learned before reviews existed are spread over the coming days', () async {
      final keys = [for (var i = 0; i < 25; i++) 'alphabet:L$i'];
      await _reset({'learned': keys});
      final dues = [for (final k in keys) UserData.instance.toJson()['reviews'][k]['d']];
      expect(dues.where((d) => d == _day(0)), hasLength(UserData.reviewSessionSize));
      expect(dues.where((d) => d == _day(1)), hasLength(UserData.reviewSessionSize));
      expect(dues.where((d) => d == _day(2)), hasLength(5));
    });

    test('syncing keeps the most recently answered schedule', () async {
      final data = UserData.instance;
      data.markLearned(_a); // answered now
      data.merge({
        'learned': [_a.key, _b.key],
        'reviews': {
          _a.key: {'b': 4, 'd': _day(14), 't': 1}, // older: ignored
        },
      });
      expect(data.reviewOf(_a)!.box, 1);
      // Learned on the account without a schedule: gets one.
      expect(data.reviewOf(_b), isNotNull);

      data.clear();
      expect(data.reviewOf(_a), isNull);
    });
  });

  group('daily goal', () {
    setUp(_reset);

    test('reaching it is noticed once and counted per day', () {
      final data = UserData.instance;
      AppSettings.instance.dailyGoal = 10;
      expect(data.goalReachedToday, isFalse);

      data.markLearned(_a); // +5 daily visit, +10 sign
      expect(data.goalReachedToday, isTrue);
      expect(data.goalPending, isTrue);
      data.takeGoal();

      data.markLearned(_b);
      expect(data.goalPending, isFalse);
      expect(data.goalDaysCount, 1);
      expect(data.toJson()['goalDays'], [_day(0)]);
    });

    test('no goal, nothing to reach', () {
      AppSettings.instance.dailyGoal = 0;
      UserData.instance.markLearned(_a);
      expect(UserData.instance.goalPending, isFalse);
      expect(UserData.instance.goalDaysCount, 0);
    });

    test('unlocks Goal Getter', () {
      AppSettings.instance.dailyGoal = 10;
      UserData.instance.markLearned(_a);
      final all = Achievement.all(UserData.instance, const [_a, _b]);
      expect(all.firstWhere((a) => a.id == 'goal_getter').level, 1);
    });
  });

  group('screens', () {
    // Load the signs once, outside the widget tests' fake clock (a future
    // cached inside one widget test would never complete in the next).
    setUpAll(() async {
      await _reset();
      await SignRepository.instance.all();
    });
    setUp(_reset);

    testWidgets('review asks a missed sign again, then finishes', (tester) async {
      await _reset({
        'reviews': _reviews({'alphabet:A': (2, 0)}),
      });
      await _pumpPhone(tester, const QuizScreen(type: QuizType.review));
      expect(find.text('1 / 1'), findsOneWidget);

      final right = find.byKey(const ValueKey('option-alphabet:A'));
      final wrong = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('option-') &&
            w.key != right.evaluate().single.widget.key,
      );
      await tester.tap(wrong.first);
      await _settle(tester);
      // Missed, so it isn't over yet.
      await tester.tap(find.text('Next'));
      await _settle(tester);

      // Missed: asked once more at the end.
      expect(find.text('2 / 2'), findsOneWidget);
      expect(UserData.instance.toJson()['reviews']['alphabet:A']['b'], 0);
      await tester.tap(right);
      await _settle(tester);
      await tester.tap(find.text('See results'));
      await _settle(tester);

      expect(find.text('Quiz result'), findsOneWidget);
      expect(find.text('⭐ +${UserData.reviewXp(1)} XP'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      expect(UserData.instance.toJson()['reviews']['alphabet:A']['d'], _day(1));
      expect(UserData.instance.stat('reviews'), 1);
    });

    testWidgets('review with nothing due says so', (tester) async {
      await _pumpPhone(tester, const QuizScreen(type: QuizType.review));
      expect(find.text('All caught up!'), findsOneWidget);
    });

    testWidgets('learn screen shows reviews due and the daily goal', (tester) async {
      await _reset({
        'learned': ['alphabet:A'],
        'reviews': _reviews({'alphabet:A': (1, 0)}),
      });
      await _pumpPhone(tester, const LearnScreen());
      await tester.scrollUntilVisible(find.text('1 sign to review'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('1 sign to review'), findsOneWidget);
      expect(find.text('⭐ Daily goal'), findsOneWidget);
      expect(find.text('0 / ${AppSettings.instance.dailyGoal} XP'), findsOneWidget);
    });
  });
}
