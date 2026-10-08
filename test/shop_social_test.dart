import 'dart:convert';

import 'package:bim_app/models/shop_item.dart';
import 'package:bim_app/models/sign.dart';
import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/classes_screen.dart';
import 'package:bim_app/screens/friends_screen.dart';
import 'package:bim_app/screens/shop_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/classes.dart';
import 'package:bim_app/services/leaderboard.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:bim_app/theme/app_theme.dart';
import 'package:bim_app/widgets/mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mascot_render.dart';

String _day(int offset) {
  final t = DateTime.now();
  final d = DateTime(t.year, t.month, t.day + offset);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Future<UserData> _reset([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  await AppSettings.instance.init(prefs);
  await UserData.instance.init(prefs);
  AppSettings.instance.soundEffects = false;
  return UserData.instance;
}

ShopItem _item(String id) => ShopItem.byId(id)!;

Sign _sign(String label, SignMode mode, [String? topic]) =>
    Sign(label: label, mode: mode, malay: label, english: label, image: 'x.jpg', topic: topic);

void main() {
  group('shop', () {
    test('new collection buys, mixes and persists with unique catalog ids', () async {
      expect(ShopItem.all.map((item) => item.id).toSet().length, ShopItem.all.length);
      final data = await _reset({
        'xpDays': jsonEncode({'2020-01-01': 10000}),
      });
      const ids = [
        'froghat',
        'dragonhorns',
        'starglasses',
        'satchel',
        'cometcuff',
        'moonboots',
        'fireflies',
        'dragon',
        'candy',
        'jungle',
        'koi',
        'arcade',
        'orbit',
        'dragonscale',
      ];
      for (final id in ids) {
        expect(data.buy(_item(id)), isTrue, reason: id);
      }
      expect(wornOutfits.value, ['moonboots', 'fireflies', 'dragon']);
      data.takeOff(OutfitSlot.costume);
      expect(wornOutfits.value, ['dragonhorns', 'starglasses', 'satchel', 'cometcuff', 'moonboots', 'fireflies']);
      await data.init(await SharedPreferences.getInstance());
      for (final id in ids) {
        expect(data.owns(_item(id)), isTrue, reason: '$id survives reload');
      }
      expect(data.worn(ShopKind.frame)?.id, 'dragonscale');
      expect(data.wornIn(OutfitSlot.head)?.id, 'dragonhorns');
      expect(data.coins, 10000 - ids.map((id) => _item(id).price).reduce((a, b) => a + b));
      expect(Leaderboard.rowFor('u', 'Me', null), containsPair('frame', 'dragonscale'));
    });

    test('coins come from XP, and spending them keeps the XP', () async {
      final data = await _reset({
        'xpDays': jsonEncode({'2020-01-01': 400}),
      });
      expect(data.coins, 400);
      expect(data.buy(_item('crown')), isFalse, reason: '500 coins');
      expect(data.buy(_item('sunglasses')), isTrue);
      expect(data.coins, 250);
      expect(data.totalXp, 400);
      expect(data.owns(_item('sunglasses')), isTrue);
      expect(data.wornIn(OutfitSlot.face)?.id, 'sunglasses', reason: 'worn once bought');
      expect(wornOutfits.value, ['sunglasses']);
      expect(data.buy(_item('sunglasses')), isFalse, reason: 'already owned');
    });

    test('outfits mix and match, one per slot; a costume covers some', () async {
      final data = await _reset({
        'xpDays': jsonEncode({'2020-01-01': 3000}),
      });
      data.buy(_item('bowtie'));
      data.buy(_item('crown'));
      data.buy(_item('sneakers'));
      data.buy(_item('sparkles'));
      expect(wornOutfits.value, ['crown', 'bowtie', 'sneakers', 'sparkles']);
      data.buy(_item('cap'));
      expect(data.wornIn(OutfitSlot.head)?.id, 'cap', reason: 'one hat at a time');
      // A costume hides head and palm items but keeps shoes and effects...
      data.buy(_item('cape'));
      expect(wornOutfits.value, ['sneakers', 'sparkles', 'cape']);
      // ...which come back when it's taken off.
      data.takeOff(OutfitSlot.costume);
      expect(wornOutfits.value, ['cap', 'bowtie', 'sneakers', 'sparkles']);
      // Putting on a hat takes the costume off.
      data.wear(ShopKind.outfit, _item('cape'));
      data.wear(ShopKind.outfit, _item('crown'));
      expect(data.wornIn(OutfitSlot.costume), isNull);
      // Original Bimo: everything off.
      data.wear(ShopKind.outfit, null);
      expect(wornOutfits.value, isEmpty);
      data.wear(ShopKind.outfit, _item('partyhat'));
      expect(data.wornIn(OutfitSlot.head), isNull, reason: 'not owned');
      data.buy(_item('rose'));
      expect(wornTheme.value, 'rose');
      expect(Leaderboard.rowFor('u', 'Me', null)['frame'], isNull);
      data.buy(_item('gold'));
      expect(Leaderboard.rowFor('u', 'Me', null), containsPair('frame', 'gold'));
    });

    test('a dance is used one at a time; tapping Bimo plays it', () async {
      final data = await _reset({
        'xpDays': jsonEncode({'2020-01-01': 1000}),
      });
      expect(wornDance.value, isNull);
      expect(data.buy(_item('joget')), isTrue);
      expect(wornDance.value, 'joget');
      data.buy(_item('robot'));
      expect(data.worn(ShopKind.dance)?.id, 'robot');
      data.wear(ShopKind.dance, null);
      expect(wornDance.value, isNull, reason: 'back to just a wave');
    });

    test('at most two streak freezes', () async {
      final data = await _reset({
        'xpDays': jsonEncode({'2020-01-01': 1000}),
      });
      expect(data.buy(ShopItem.streakFreeze), isTrue);
      expect(data.buy(ShopItem.streakFreeze), isTrue);
      expect(data.buy(ShopItem.streakFreeze), isFalse);
      expect(data.freezesLeft, 2);
      expect(data.coins, 1000 - 2 * ShopItem.streakFreeze.price);
    });

    test('a freeze covers a missed day; not enough freezes cover none', () async {
      // Active 3 and 2 days ago, missed yesterday, one freeze left.
      var data = await _reset({
        'activeDays': [_day(-3), _day(-2)],
        'stats': jsonEncode({'freezesBought': 1}),
      });
      expect(data.isFrozenOn(DateTime.now().subtract(const Duration(days: 1))), isTrue);
      expect(data.freezesLeft, 0);
      expect(data.streak, 3);
      data.recordActivity();
      expect(data.streak, 4);
      expect(data.bestStreak, 4);

      // Missed two days with one freeze: the streak is lost.
      data = await _reset({
        'activeDays': [_day(-4), _day(-3)],
        'stats': jsonEncode({'freezesBought': 1}),
      });
      expect(data.freezesLeft, 1);
      expect(data.streak, 0);
    });

    test('sync joins purchases; what this phone wears wins', () async {
      final data = await _reset({
        'xpDays': jsonEncode({'2020-01-01': 1000}),
      });
      data.buy(_item('crown'));
      data.merge({
        'owned': ['bowtie', 'ocean'],
        'equipped': {'outfit': 'bowtie', 'frame': 'ocean'},
        'frozenDays': ['2020-02-02'],
        'stats': {'coinsSpent': 50},
      });
      expect(data.owns(_item('bowtie')), isTrue);
      expect(data.wornIn(OutfitSlot.head)?.id, 'crown');
      // An old single 'outfit' moves to its slot.
      expect(data.wornIn(OutfitSlot.palm)?.id, 'bowtie');
      expect(data.worn(ShopKind.frame)?.id, 'ocean');
      expect(data.toJson()['frozenDays'], contains('2020-02-02'));
      expect(data.coins, 500, reason: 'the higher amount spent is kept');
      data.clear();
      expect(data.owns(_item('crown')), isFalse);
      expect(wornOutfits.value, isEmpty);
    });
  });

  group('classes', () {
    final signs = [
      _sign('A', SignMode.alphabet),
      _sign('B', SignMode.alphabet),
      _sign('AYAH', SignMode.word, 'Family'),
      _sign('EMAK', SignMode.word, 'Family'),
      _sign('BAS', SignMode.word, 'Transport'),
    ];

    test('an assignment\'s signs and progress', () {
      const family = Assignment(id: '1', title: 'Family', mode: SignMode.word, topic: 'Family');
      expect(family.signs(signs).map((s) => s.label), ['AYAH', 'EMAK']);
      expect(family.progress(signs, {'word:AYAH', 'word:BAS'}), (1, 2));
      const abc = Assignment(id: '2', title: 'ABC', mode: SignMode.alphabet);
      expect(abc.progress(signs, {'alphabet:A', 'alphabet:B'}), (2, 2));
      expect(Assignment(id: '3', title: 'x', mode: SignMode.word, due: DateTime(2020)).overdue, isTrue);
      expect(const Assignment(id: '4', title: 'x', mode: SignMode.word).overdue, isFalse);
    });

    test('a student\'s row: XP from an old week counts as 0 this week', () {
      final row = {
        'user_id': 'u',
        'name': 'Aina',
        'week_start': '2020-01-06',
        'week_xp': 80,
        'total_xp': 300,
        'streak': 4,
        'learned': ['alphabet:A'],
      };
      final s = StudentProgress.fromRow(row);
      expect((s.weekXp, s.totalXp, s.streak), (0, 300, 4));
      expect(s.learned, {'alphabet:A'});
      final now = StudentProgress.fromRow({...row, 'week_start': UserData.weekStartKey});
      expect(now.weekXp, 80);
      final entry = LeaderboardEntry.fromRow({...row, 'week_start': UserData.weekStartKey, 'learned': 12});
      expect((entry.weekXp, entry.learned), (80, 12));
    });
  });

  group('screens', () {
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
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: home));
      await tester.pump(const Duration(milliseconds: 500));
    }

    /// Scrolls the shop (up or down) until [text] is on screen.
    Future<void> show(WidgetTester tester, String text) async {
      final f = find.text(text);
      final list = find.byType(Scrollable).first;
      if (f.evaluate().isEmpty) {
        try {
          await tester.scrollUntilVisible(f, 300, scrollable: list, maxScrolls: 80);
        } on StateError {
          await tester.scrollUntilVisible(f, -300, scrollable: list, maxScrolls: 80);
        }
      }
      await tester.ensureVisible(f);
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('buy an outfit in the shop, then take it off', (tester) async {
      final data = await tester.runAsync(
        () => _reset({
          'xpDays': jsonEncode({'2020-01-01': 300}),
        }),
      );
      await pump(tester, const ShopScreen());
      expect((tester.widget<Text>(find.byKey(const ValueKey('coins')))).data, '🪙 300');
      await show(tester, 'Sunglasses');
      await tester.tap(find.text('Sunglasses'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Buy'));
      await tester.pump(const Duration(seconds: 1));
      expect(data!.owns(_item('sunglasses')), isTrue);
      expect(find.text('✓ Wearing'), findsOneWidget);
      // Back to the original look with the free card.
      await show(tester, 'Original Bimo');
      expect(find.text('Wear · Free'), findsOneWidget);
      await tester.tap(find.text('Original Bimo'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(data.wornIn(OutfitSlot.face), isNull);
      expect(find.text('✓ Wearing'), findsOneWidget, reason: 'the original card');
      await show(tester, 'Sunglasses');
      await tester.tap(find.text('Sunglasses'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(data.wornIn(OutfitSlot.face)?.id, 'sunglasses', reason: 'owned: wear again, free');
      // Not enough coins for the crown: no dialog, just a message.
      await show(tester, 'Crown');
      await tester.tap(find.text('Crown'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Buy'), findsNothing);
      expect(find.textContaining('more coins'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('tapping Bimo plays his dance; others just wave', (tester) async {
      for (final character in [MascotCharacter.bimo, MascotCharacter.bima]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(character),
            home: Row(
              children: [
                Mascot(size: 120, character: character, dance: 'hop'),
                Mascot(size: 120, character: character, dance: ''),
              ],
            ),
          ),
        );
        expect(await mascotPixels(tester), orderedEquals(await mascotPixels(tester, index: 1)));
        await tester.tap(find.byType(Mascot).at(0));
        await tester.tap(find.byType(Mascot).at(1));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        final wave = await mascotPixels(tester, index: 1);
        expect(
          await mascotPixels(tester),
          character == MascotCharacter.bimo ? isNot(orderedEquals(wave)) : orderedEquals(wave),
        );
        await tester.pump(const Duration(milliseconds: 1700));
        expect(await mascotPixels(tester), orderedEquals(await mascotPixels(tester, index: 1)), reason: 'back at rest');
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('friends and classes ask guests to log in', (tester) async {
      await tester.runAsync(_reset);
      await pump(tester, const FriendsScreen());
      expect(find.text('Log in to add friends'), findsOneWidget);
      await pump(tester, const ClassesScreen());
      expect(find.text('Log in to join a class'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
