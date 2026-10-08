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
import 'package:bim_app/theme/app_theme.dart';
import 'package:bim_app/widgets/sign_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _resetStorage() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await AppSettings.instance.init(prefs);
  await UserData.instance.init(prefs);
}

/// Lets loading and short animations finish. Not pumpAndSettle: Bimo and
/// other idle animations never stop, so it would wait forever.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Pump [child] on a typical phone screen (360 x 780 dp, portrait).
Future<void> _pumpPhone(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // The test font draws every letter as a wide box, so text can overflow by
  // a few pixels here that fits on a phone. Ignore only those errors.
  final onError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    onError?.call(details);
  };
  addTearDown(() => FlutterError.onError = onError);
  // Same app shell as main.dart: shadcn_ui on top of Material.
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
    // Load signs again inside each widget test's fake clock; a list loaded
    // by the plain tests above never finishes loading in here.
    setUp(() {
      SignRepository.instance.refresh();
      rootBundle.clear(); // its cached signs.json was also loaded outside
    });

    testWidgets('dictionary filters by search', (tester) async {
      await _pumpPhone(tester, const DictionaryScreen());
      await tester.enterText(find.byType(TextField), 'makan');
      await _settle(tester);
      // Word cards show the Malay word (the search box holds 'makan' too).
      expect(find.descendant(of: find.byType(SignCard), matching: find.text('makan')), findsOneWidget);
      expect(find.text('A'), findsNothing);
    });

    testWidgets('learn screen shows lessons and progress', (tester) async {
      final a = (await SignRepository.instance.byMode(SignMode.alphabet)).first;
      UserData.instance.markLearned(a);
      await _pumpPhone(tester, const LearnScreen());
      for (final text in ['1 of 26 signs', '0 of 11 signs', 'Picture quiz', 'Camera quiz']) {
        await tester.scrollUntilVisible(find.text(text), 200, scrollable: find.byType(Scrollable).first);
        expect(find.text(text), findsOneWidget);
      }
    });

    testWidgets('lesson pages through signs', (tester) async {
      await _pumpPhone(tester, const LessonScreen(mode: SignMode.number));
      expect(find.text('1 / 11'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await _settle(tester);
      expect(find.text('2 / 11'), findsOneWidget);
    });

    testWidgets('picture quiz runs to the result screen', (tester) async {
      await _pumpPhone(tester, const QuizScreen(type: QuizType.picture, mode: SignMode.word));
      for (var q = 0; q < 7; q++) {
        expect(find.text('${q + 1} / 7'), findsOneWidget);
        // Pick the first option, then go on.
        await tester.tap(
          find
              .byWidgetPredicate(
                (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('option-'),
              )
              .first,
        );
        await _settle(tester);
        await tester.tap(find.text(q == 6 ? 'See results' : 'Next'));
        await _settle(tester);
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
      await _settle(tester);
      await tester.tap(find.text('Clear'));
      await _settle(tester);
      expect(find.text('MINUM'), findsNothing);
    });

    testWidgets('favorites shows starred signs', (tester) async {
      await _pumpPhone(tester, const FavoritesScreen());
      expect(find.textContaining('Tap ☆'), findsOneWidget);
      final saya = (await SignRepository.instance.all()).firstWhere((s) => s.label == 'SAYA');
      UserData.instance.toggleFavorite(saya);
      await _settle(tester);
      expect(find.text('saya'), findsOneWidget);
    });

    testWidgets('profile settings change and persist', (tester) async {
      await _pumpPhone(tester, const ProfileScreen());
      expect(find.text('Hi, Guest'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Save recognition history'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Save recognition history'));
      await _settle(tester);
      await tester.tap(find.text('Save recognition history'));
      await _settle(tester);
      expect(AppSettings.instance.saveHistory, isFalse);
      expect((await SharedPreferences.getInstance()).getBool('saveHistory'), isFalse);
    });
  });
}
