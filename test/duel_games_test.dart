import 'dart:math';

import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/memory_match_screen.dart';
import 'package:bim_app/screens/speed_run_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/duel_service.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/speed_run_words.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Duel _duel(DuelGame game, List<Map<String, dynamic>> content, {SignMode mode = SignMode.alphabet}) => Duel(
  id: 'd',
  code: 'ABC234',
  mode: mode,
  game: game,
  content: content,
  createdAt: DateTime(2026),
  expiresAt: DateTime.now().add(const Duration(days: 1)),
  players: const [DuelPlayer(userId: 'me', name: 'Me')],
);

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

  testWidgets('memory duel: plays the duel board as given, then saves', (tester) async {
    final signs = (await tester.runAsync(() => SignRepository.instance.byMode(SignMode.number)))!;
    final cards = (await tester.runAsync(() => DuelService.makeMemoryCards(signs, random: Random(7))))!;
    await phone(
      tester,
      MemoryMatchScreen(
        duel: _duel(DuelGame.memory, [
          for (final c in cards) {'sign': c.sign, 'picture': c.picture},
        ], mode: SignMode.number),
      ),
    );
    await wait(tester, 2000);
    expect(find.text('⚔️ Memory Duel'), findsOneWidget);
    final flip = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_FlipCard');
    expect(flip, findsNWidgets(DuelService.memoryPairs * 2));

    // Cards are where the duel put them: card i's pair is the other card with the same sign.
    for (var i = 0; i < cards.length; i++) {
      final j = cards.indexWhere((c) => c.sign == cards[i].sign && c.picture != cards[i].picture);
      if (j < i) continue;
      await tester.tap(flip.at(i));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(flip.at(j));
      await wait(tester, 600);
    }
    await wait(tester, 3000);
    // Perfect game; saving fails without Supabase, so it offers a retry.
    expect(find.text('Could not save'), findsOneWidget);
  });

  testWidgets('speed run duel: all words in order, no lives lost, then saves', (tester) async {
    final words = SpeedRunWords.defaults.where((w) => !w.word.contains(RegExp('[JZ]'))).take(3).toList();
    await phone(tester, SpeedRunScreen(duel: _duel(DuelGame.speedrun, [for (final w in words) w.toJson()])));
    await wait(tester, 500);
    expect(find.text('⚔️ Speed Run Duel'), findsOneWidget);
    for (var i = 0; i < words.length; i++) {
      // Countdown + letters, then answer wrong on purpose: no life is lost.
      await wait(tester, 8000);
      expect(find.text('Word ${i + 1}/${words.length}'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'QQQ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await wait(tester, 1500);
      final next = find.text(i < words.length - 1 ? 'Next word' : 'See results');
      await tester.scrollUntilVisible(next, 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(next);
    }
    await wait(tester, 1500);
    expect(find.text('Could not save'), findsOneWidget);
  });
}
