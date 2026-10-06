import 'package:bim_app/screens/memory_match_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Not pumpAndSettle: Bimo's idle animation never stops.
Future<void> _wait(WidgetTester tester, [int ms = 1500]) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await AppSettings.instance.init(prefs);
    await UserData.instance.init(prefs);
    AppSettings.instance.soundEffects = false;
    // Text-to-speech has no plugin in tests.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (_) async => null,
    );
  });

  test('stars and XP: fewer moves score more', () {
    expect(UserData.memoryStars(pairs: 6, moves: 6), 3);
    expect(UserData.memoryStars(pairs: 6, moves: 12), 2);
    expect(UserData.memoryStars(pairs: 6, moves: 30), 1);
    expect(UserData.memoryXp(pairs: 6, stars: 3), 15);
  });

  testWidgets('play an easy alphabet board to the end', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final onError = FlutterError.onError;
    FlutterError.onError = (d) => d.exceptionAsString().contains('overflowed') ? null : onError?.call(d);
    addTearDown(() => FlutterError.onError = onError);

    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const MemoryMatchScreen()));
    await _wait(tester);
    await tester.scrollUntilVisible(find.text('Start'), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await _wait(tester);

    final cards = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_FlipCard');
    expect(cards, findsNWidgets(12));
    // True once matched, and for every card after the board is finished.
    bool matched(int i) =>
        cards.evaluate().isEmpty ||
        find.descendant(of: cards.at(i), matching: find.byIcon(Icons.check_circle_rounded)).evaluate().isNotEmpty;

    // Try every pair of cards that isn't matched yet.
    for (var i = 0; i < 12; i++) {
      for (var j = i + 1; j < 12 && !matched(i); j++) {
        if (matched(j)) continue;
        await tester.tap(cards.at(i));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(cards.at(j));
        await _wait(tester, 1200);
      }
    }
    await _wait(tester);

    expect(find.text('Moves'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Play again'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Signs you matched'), findsOneWidget);
    expect(UserData.instance.stat('memoryGames'), 1);
    expect(UserData.instance.memoryBestStars('alphabet:6'), greaterThan(0));
    expect(UserData.instance.xpToday, greaterThan(0));
  });
}
