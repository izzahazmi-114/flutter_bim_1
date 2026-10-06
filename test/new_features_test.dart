import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/true_false_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/duel_service.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:bim_app/widgets/duel_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await AppSettings.instance.init(prefs);
    await UserData.instance.init(prefs);
    AppSettings.instance.soundEffects = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (_) async => null,
    );
  });

  Future<void> phone(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final onError = FlutterError.onError;
    FlutterError.onError = (d) => d.exceptionAsString().contains('overflowed') ? null : onError?.call(d);
    addTearDown(() => FlutterError.onError = onError);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: screen));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
  }

  Future<void> wait(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  test('new badges unlock from the new games and duels', () async {
    final data = UserData.instance;
    final signs = await SignRepository.instance.all();
    int level(String id) => Achievement.all(data, signs).firstWhere((a) => a.id == id).level;

    expect(level('defender'), 0);
    data.recordDefender(score: 650, letters: 30);
    expect(level('defender'), 1);
    expect(level('defender_score'), 2);

    data.recordBimoSays('number', longest: 8, rounds: 8);
    expect(level('bimo_says'), 2);

    data.recordTrueFalse(score: 300, correct: 26);
    expect(level('true_false'), 2);

    data.recordMemory('alphabet:10', pairs: 10, moves: 12);
    expect(level('card_shark'), 1);
    expect(level('photo_memory'), 1);

    data.countDuelPlayed();
    data.recordDuelResult('duel-1', won: true);
    data.recordDuelResult('duel-1', won: true); // counted once
    expect(data.stat('duelsWon'), 1);
    expect(level('duelist'), 1);
    expect(level('champion'), 1);
  });

  testWidgets('true or false: answer with the buttons until time runs out', (tester) async {
    await phone(tester, const TrueFalseScreen());
    await wait(tester, 500);
    expect(find.text('True or False'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Play'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Play'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await wait(tester, 2500); // countdown
    expect(find.text('Is this…'), findsWidgets);

    // Always say "True": about half are right, and wrong ones cost 3 s.
    for (var i = 0; i < 12; i++) {
      await tester.tap(find.text('True'));
      await wait(tester, 300);
    }
    expect(find.textContaining('⭐'), findsOneWidget);
    await wait(tester, 62000);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await wait(tester, 1500);
    expect(find.text('points'), findsOneWidget);
    expect(UserData.instance.stat('trueFalseGames'), 1);
    await tester.scrollUntilVisible(find.text('Play again'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Play again'), findsOneWidget);
  });

  testWidgets('duel banner says who won, opens on tap and hides by itself', (tester) async {
    final duel = Duel(
      id: 'd',
      code: 'ABC234',
      mode: SignMode.alphabet,
      game: DuelGame.memory,
      content: const [],
      createdAt: DateTime(2026),
      expiresAt: DateTime(2027),
      // Not logged in in tests, so "me" is nobody and the friend is the first player.
      players: const [DuelPlayer(userId: 'f', name: 'Hafiz', score: 20, timeMs: 1, finished: true)],
    );
    var tapped = false;
    await phone(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showDuelToast(context, duel, onTap: () => tapped = true),
              child: const Text('show'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('show'));
    await wait(tester, 600);
    expect(find.textContaining('Hafiz finished your'), findsOneWidget);
    await tester.tap(find.textContaining('Hafiz finished your'));
    expect(tapped, isTrue);
    await wait(tester, 800);
    expect(find.textContaining('Hafiz finished your'), findsNothing);

    // Without a tap it goes away after a few seconds.
    await tester.tap(find.text('show'));
    await wait(tester, 600);
    expect(find.textContaining('Hafiz finished your'), findsOneWidget);
    await wait(tester, 6000);
    expect(find.textContaining('Hafiz finished your'), findsNothing);
  });
}
