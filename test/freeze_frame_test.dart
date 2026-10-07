import 'dart:math';

import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/screens/freeze_frame_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/freeze_frame_game.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

FreezeFrameGame _game() => FreezeFrameGame(labels: ['A', 'B', 'C', 'D'], random: Random(1));

void _run(FreezeFrameGame g, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += 0.05) {
    g.update(0.05);
  }
}

void main() {
  group('rules', () {
    test('the sign flashes, then hides for recall', () {
      final g = _game();
      expect(g.phase, FramePhase.flash);
      _run(g, g.flashSeconds + 0.05);
      expect(g.phase, FramePhase.recall);
    });

    test('signing it while hidden scores, then the next round flashes shorter', () {
      final g = _game();
      final firstFlash = g.flashSeconds;
      _run(g, firstFlash + 0.05);
      expect(g.sign('nothing like it'), isFalse);
      expect(g.sign(g.target), isTrue);
      expect(g.phase, FramePhase.right);
      expect(g.lastPoints, inInclusiveRange(10, 15));
      expect(g.signed, 1);
      final first = g.target;
      _run(g, FreezeFrameGame.resultSeconds + 0.05);
      expect(g.round, 2);
      expect(g.phase, FramePhase.flash);
      expect(g.flashSeconds, lessThan(firstFlash));
      expect(g.target, isNot(first)); // never the same sign twice in a row
    });

    test('signing during the flash does not count until it hides — then a held sign does', () {
      final g = _game();
      expect(g.sign(g.target), isFalse);
      expect(g.phase, FramePhase.flash);
      _run(g, g.flashSeconds + 0.05);
      expect(g.phase, FramePhase.right);
      expect(g.lastPoints, 15);
    });

    test('running out of time costs a life; three ends the game', () {
      final g = _game();
      for (var life = 3; life > 0; life--) {
        _run(g, g.flashSeconds + 0.05);
        _run(g, FreezeFrameGame.recallSeconds + 0.05);
        expect(g.phase, FramePhase.missed);
        expect(g.lives, life - 1);
        _run(g, FreezeFrameGame.resultSeconds + 0.05);
      }
      expect(g.over, isTrue);
      expect(g.score, 0);
    });

    test('the flash never gets shorter than 0.4 s', () {
      final g = _game()..round = 50;
      expect(g.flashSeconds, 0.4);
    });
  });

  group('saving', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppSettings.instance.init(prefs);
      await UserData.instance.init(prefs);
    });

    test('best score, XP and the Quick Snap badge', () {
      final data = UserData.instance;
      expect(data.recordFreezeFrame(score: 140, signed: 10), isTrue);
      expect(data.recordFreezeFrame(score: 30, signed: 2), isFalse);
      expect(data.freezeFrameBestScore, 140);
      expect(data.stat('freezeFrameSigns'), 12);
      expect(data.xpToday, UserData.xpDailyVisit + UserData.freezeFrameXp(10) + UserData.freezeFrameXp(2));
      expect(Achievement.all(data, const []).firstWhere((a) => a.id == 'freeze_frame').level, 1);
    });
  });

  group('screen', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await AppSettings.instance.init(prefs);
      await UserData.instance.init(prefs);
      // Loaded outside the widget test's fake clock (see review_and_goal_test).
      await SignRepository.instance.all();
    });

    testWidgets('intro offers letters or numbers', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ShadApp.custom(
          theme: ShadThemeData(brightness: Brightness.light, colorScheme: const ShadZincColorScheme.light()),
          appBuilder: (context) => MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => ShadAppBuilder(child: child!),
            home: const FreezeFrameScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('📸 Freeze Frame'), findsOneWidget);
      expect(find.textContaining('Letters'), findsOneWidget);
      expect(find.textContaining('Numbers'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
    });
  });
}
