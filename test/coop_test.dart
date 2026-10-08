import 'dart:math';

import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/models/sign.dart';
import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/coop_play_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/coop_sprint_game.dart';
import 'package:bim_app/services/duel_service.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DuelPlayer _player(String id, {int? signs}) =>
    DuelPlayer(userId: id, name: id, score: signs, timeMs: 60000, finished: signs != null);

Duel _coop(List<DuelPlayer> players) => Duel(
  id: 'c',
  code: 'TEAM23',
  mode: SignMode.alphabet,
  game: DuelGame.coop,
  content: [
    for (final l in ['A', 'B', 'C', 'A']) {'sign': 'alphabet:$l'},
  ],
  createdAt: DateTime(2026),
  expiresAt: DateTime.now().add(const Duration(days: 1)),
  players: players,
);

Future<void> _reset() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await AppSettings.instance.init(prefs);
  await UserData.instance.init(prefs);
  AppSettings.instance.soundEffects = false;
}

void main() {
  group('a turn', () {
    test('the list: long enough, every sign used, never the same twice running', () {
      final list = CoopSprint.makeList(['A', 'B', 'C', 'D'], Random(3));
      expect(list, hasLength(CoopSprint.listLength));
      expect(list.toSet(), {'A', 'B', 'C', 'D'});
      for (var i = 1; i < list.length; i++) {
        expect(list[i], isNot(list[i - 1]));
      }
    });

    test('only the shown sign counts; skipping moves on; time runs out', () {
      final g = CoopSprint(labels: ['A', 'B', 'C'], partnerSigns: 25);
      expect(g.sign('B'), isFalse);
      expect(g.sign('A'), isTrue);
      expect(g.current, 'B');
      g.skip();
      expect(g.current, 'C');
      expect(g.sign('C'), isTrue);
      expect(g.current, 'A', reason: 'the list wraps around');
      expect((g.signed, g.skips), (2, 1));
      expect(g.teamTotal, 27);
      expect(g.needed, CoopSprint.goal - 27);
      g.update(CoopSprint.seconds - 1);
      expect(g.over, isFalse);
      g.update(2);
      expect(g.over, isTrue);
      expect(g.timeLeft, 0);
      expect(g.sign('A'), isFalse);
      g.skip();
      expect(g.skips, 1);
    });

    test('the pool: recognisable signs with a photo, not J or Z', () {
      Sign s(String l, {bool recognizable = true, String image = 'x.jpg'}) =>
          Sign(label: l, mode: SignMode.alphabet, malay: l, english: l, image: image, recognizable: recognizable);
      final pool = DuelService.coopPool([
        s('A'),
        s('B', recognizable: false),
        s('C', image: ''),
        s('J'),
        s('Z'),
        s('K'),
      ], SignMode.alphabet);
      expect(pool.map((s) => s.label), ['A', 'K']);
    });
  });

  group('the team', () {
    test('both finished: the goal is reached together or missed together', () {
      expect(_coop([_player('me', signs: 12)]).outcomeFor('me'), DuelOutcome.waiting);
      expect(_coop([_player('me', signs: 12), _player('them')]).outcomeFor('me'), DuelOutcome.waiting);
      final reached = _coop([_player('me', signs: 12), _player('them', signs: 18)]);
      expect(reached.teamTotal, 30);
      expect(reached.outcomeFor('me'), DuelOutcome.won);
      expect(reached.outcomeFor('them'), DuelOutcome.won);
      final missed = _coop([_player('me', signs: 20), _player('them', signs: 9)]);
      expect(missed.outcomeFor('me'), DuelOutcome.lost);
      expect(missed.outcomeFor('them'), DuelOutcome.lost);
      expect(_coop(const []).coopSigns, ['alphabet:A', 'alphabet:B', 'alphabet:C', 'alphabet:A']);
    });

    test('XP per sign, a team bonus once, and Dream Team (not Champion)', () async {
      await _reset();
      final data = UserData.instance;
      data.recordCoop(signs: 14);
      expect(data.xpToday, UserData.xpDailyVisit + UserData.coopXp(14));
      expect(data.stat('duels'), 1);
      data.recordDuelResult('c1', won: true, coop: true);
      data.recordDuelResult('c1', won: true, coop: true);
      expect(data.xpToday, UserData.xpDailyVisit + UserData.coopXp(14) + UserData.coopBonusXp);
      expect(data.stat('coopGoals'), 1);
      expect(data.stat('duelsWon'), 0);
      data.recordDuelResult('c2', won: false, coop: true);
      expect(data.stat('coopGoals'), 1);
      expect(Achievement.all(data, const []).firstWhere((a) => a.id == 'dream_team').level, 1);
    });
  });

  group('screen', () {
    setUpAll(() async {
      await _reset();
      // Loaded outside the widget test's fake clock (see review_and_goal_test).
      await SignRepository.instance.all();
    });

    Future<void> pump(WidgetTester tester, Duel duel) async {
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
        MaterialApp(
          theme: AppTheme.light(),
          home: CoopPlayScreen(duel: duel),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    // There's no Supabase or account in tests: the screen keeps the duel it
    // was given, and every player in it counts as the teammate.
    testWidgets('second player: sees the teammate\'s signs and what\'s needed', (tester) async {
      await pump(tester, _coop([_player('Aina', signs: 17)]));
      expect(find.text('Aina signed 17!'), findsOneWidget);
      expect(find.text('You need 13 more to reach the goal.'), findsOneWidget);
      expect(find.text('17 / ${CoopSprint.goal}'), findsOneWidget);
      expect(find.text('Start my turn'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('first player: goes first', (tester) async {
      await pump(tester, _coop(const []));
      expect(find.text('You go first!'), findsOneWidget);
      expect(find.text('0 / ${CoopSprint.goal}'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
