import 'package:bim_app/models/achievement.dart';
import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/screens/achievements_screen.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/sign_repository.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await AppSettings.instance.init(prefs);
    await UserData.instance.init(prefs);
  });

  Achievement byId(List<Achievement> all, String id) => all.firstWhere((a) => a.id == id);

  test('everything is locked for a new user', () async {
    final all = Achievement.all(UserData.instance, await SignRepository.instance.all());
    expect(all.where((a) => a.level > 0), isEmpty);
  });

  test('learning, favorites, recognitions and quizzes unlock badges', () async {
    final signs = await SignRepository.instance.all();
    final letters = signs.where((s) => s.mode == SignMode.alphabet).toList();
    final data = UserData.instance;
    for (final s in letters) {
      data.markLearned(s);
    }
    for (final s in signs.take(5)) {
      data.toggleFavorite(s);
    }
    data.recordRecognition(letters.first, 0.95);
    data.recordRecognition(letters.first, 0.95); // same sign within 10s: counted once
    data.recordScore('picture:alphabet', 100);

    final all = Achievement.all(data, signs);
    expect(byId(all, 'first_sign').level, 1);
    expect(byId(all, 'abc_master').level, 1);
    expect(byId(all, 'learner').level, greaterThanOrEqualTo(1));
    expect(byId(all, 'collector').level, 1);
    expect(byId(all, 'first_try').level, 1);
    expect(data.stat('recognitions'), 1);
    expect(byId(all, 'quiz_rookie').level, 1);
    expect(byId(all, 'perfect').level, 1);
    expect(byId(all, 'perfect').tierName(1), 'Bronze');
    expect(byId(all, 'number_ninja').level, 0);
  });

  testWidgets('badges screen shows locked tiles', (tester) async {
    final all = Achievement.all(UserData.instance, await tester.runAsync(SignRepository.instance.all) ?? []);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SizedBox(width: 180, height: 200, child: AchievementTile(all.first, level: 0))),
    ));
    expect(find.text('First Sign'), findsOneWidget);
    expect(find.text('0/1'), findsOneWidget);
  });
}
