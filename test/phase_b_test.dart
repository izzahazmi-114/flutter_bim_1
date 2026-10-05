import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/dictionary_screen.dart';
import 'package:bim_app/screens/favorites_screen.dart';
import 'package:bim_app/screens/history_screen.dart';
import 'package:bim_app/screens/learn_screen.dart';
import 'package:bim_app/screens/lesson_screen.dart';
import 'package:bim_app/screens/profile_screen.dart';
import 'package:bim_app/screens/quiz_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _resetStorage() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await AppSettings.instance.init(prefs);
  await UserData.instance.init(prefs);
}

/// Pump [child] on a typical phone screen (360 x 780 dp, portrait).
Future<void> _pumpPhone(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

void main() {
  setUp(_resetStorage);

  group('UserData', () {
    test('favorites toggle and persist', () async {
      final a = (await SignRepository.instance.byMode(SignMode.alphabet)).first;
      UserData.instance.toggleFavorite(a);
      expect(UserData.instance.isFavorite(a), isTrue);

      // Reload from the same storage: still there.
      await UserData.instance.init(await SharedPreferences.getInstance());
      expect(UserData.instance.isFavorite(a), isTrue);

      UserData.instance.toggleFavorite(a);
      expect(UserData.instance.isFavorite(a), isFalse);
    });

    test('history ignores the same sign held for a few seconds', () async {
      final signs = await SignRepository.instance.all();
      UserData.instance.addHistory(signs[0], 0.9);
      UserData.instance.addHistory(signs[0], 0.95);
      UserData.instance.addHistory(signs[1], 0.8);
      expect(UserData.instance.history.map((e) => e.signKey), [signs[1].key, signs[0].key]);
    });

    test('quiz best score only goes up', () {
      expect(UserData.instance.recordScore('picture:all', 60), isTrue);
      expect(UserData.instance.recordScore('picture:all', 40), isFalse);
      expect(UserData.instance.bestScore('picture:all'), 60);
    });

    test('dictionary has 146 signs with unique keys', () async {
      final signs = await SignRepository.instance.all();
      expect(signs.length, 146);
      expect(signs.map((s) => s.key).toSet().length, 146);
    });
  });

  group('screens', () {
    testWidgets('dictionary filters by search', (tester) async {
      await _pumpPhone(tester, const DictionaryScreen());
      await tester.enterText(find.byType(TextField), 'makan');
      await tester.pumpAndSettle();
      expect(find.text('MAKAN'), findsOneWidget);
      expect(find.text('A'), findsNothing);
    });

    testWidgets('learn screen shows lessons and progress', (tester) async {
      final a = (await SignRepository.instance.byMode(SignMode.alphabet)).first;
      UserData.instance.markLearned(a);
      await _pumpPhone(tester, const LearnScreen());
      expect(find.text('1 / 26 learned'), findsOneWidget);
      expect(find.text('0 / 11 learned'), findsOneWidget);
      expect(find.text('Picture quiz'), findsOneWidget);
      expect(find.text('Camera quiz'), findsOneWidget);
    });

    testWidgets('lesson pages through signs', (tester) async {
      await _pumpPhone(tester, const LessonScreen(mode: SignMode.word));
      expect(find.text('1 of 7'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      expect(find.text('2 of 7'), findsOneWidget);
    });

    testWidgets('picture quiz runs to the result screen', (tester) async {
      await _pumpPhone(tester, const QuizScreen(type: QuizType.picture, mode: SignMode.word));
      for (var q = 0; q < 7; q++) {
        expect(find.text('${q + 1} / 7'), findsOneWidget);
        // Pick the first option, then go on.
        await tester.tap(find.byType(OutlinedButton).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Quiz result'), findsOneWidget);
      expect(find.textContaining('of 7 correct'), findsOneWidget);
      expect(UserData.instance.bestScore('picture:word'), isNotNull);
    });

    testWidgets('history lists entries and can be cleared', (tester) async {
      final signs = await SignRepository.instance.all();
      UserData.instance.addHistory(signs.firstWhere((s) => s.label == 'MINUM'), 0.93);
      await _pumpPhone(tester, const HistoryScreen());
      expect(find.text('MINUM'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.delete_sweep_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('MINUM'), findsNothing);
    });

    testWidgets('favorites shows starred signs', (tester) async {
      await _pumpPhone(tester, const FavoritesScreen());
      expect(find.textContaining('Tap ☆'), findsOneWidget);
      final saya = (await SignRepository.instance.all()).firstWhere((s) => s.label == 'SAYA');
      UserData.instance.toggleFavorite(saya);
      await tester.pumpAndSettle();
      expect(find.text('SAYA'), findsOneWidget);
    });

    testWidgets('profile settings change and persist', (tester) async {
      await _pumpPhone(tester, const ProfileScreen());
      expect(find.text('Guest'), findsOneWidget);
      await tester.tap(find.text('Save recognition history'));
      await tester.pumpAndSettle();
      expect(AppSettings.instance.saveHistory, isFalse);
      expect((await SharedPreferences.getInstance()).getBool('saveHistory'), isFalse);
    });
  });
}
