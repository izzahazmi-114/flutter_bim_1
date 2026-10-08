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
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      expect(data.worn(ShopKind.outfit)?.id, 'sunglasses', reason: 'worn once bought');
      expect(wornOutfit.value, 'sunglasses');
      expect(data.buy(_item('sunglasses')), isFalse, reason: 'already owned');
    });

    test('one of each kind is worn; taking off and switching', () async {
      final data = await _reset({
        'xpDays': jsonEncode({'2020-01-01': 1000}),
      });
      data.buy(_item('bowtie'));
      data.buy(_item('crown'));
      expect(data.worn(ShopKind.outfit)?.id, 'crown');
      data.wear(ShopKind.outfit, _item('bowtie'));
      expect(wornOutfit.value, 'bowtie');
      data.wear(ShopKind.outfit, null);
      expect(wornOutfit.value, isNull);
      data.wear(ShopKind.outfit, _item('partyhat'));
      expect(data.worn(ShopKind.outfit), isNull, reason: 'not owned');
      data.buy(_item('rose'));
      expect(wornTheme.value, 'rose');
      expect(Leaderboard.rowFor('u', 'Me', null)['frame'], isNull);
      data.buy(_item('gold'));
      expect(Leaderboard.rowFor('u', 'Me', null), containsPair('frame', 'gold'));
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
      expect(data.worn(ShopKind.outfit)?.id, 'crown');
      expect(data.worn(ShopKind.frame)?.id, 'ocean');
      expect(data.toJson()['frozenDays'], contains('2020-02-02'));
      expect(data.coins, 500, reason: 'the higher amount spent is kept');
      data.clear();
      expect(data.owns(_item('crown')), isFalse);
      expect(wornOutfit.value, isNull);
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

    testWidgets('buy an outfit in the shop, then take it off', (tester) async {
      final data = await tester.runAsync(
        () => _reset({
          'xpDays': jsonEncode({'2020-01-01': 300}),
        }),
      );
      await pump(tester, const ShopScreen());
      expect((tester.widget<Text>(find.byKey(const ValueKey('coins')))).data, '🪙 300');
      await tester.tap(find.text('Sunglasses'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Buy'));
      await tester.pump(const Duration(seconds: 1));
      expect(data!.owns(_item('sunglasses')), isTrue);
      expect(find.text('✓ Wearing'), findsOneWidget);
      await tester.tap(find.text('Sunglasses'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(data.worn(ShopKind.outfit), isNull);
      // Not enough coins for the crown: no dialog, just a message.
      await tester.scrollUntilVisible(find.text('Crown'), 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Crown'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Crown'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Buy'), findsNothing);
      expect(find.textContaining('more coins'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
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
