import 'package:bim_app/models/sign.dart';
import 'package:bim_app/models/sign_mode.dart';
import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/user_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // UserData reads the daily goal when XP is earned.
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.instance.init(await SharedPreferences.getInstance());
  });

  test('merge keeps the most of both, clear empties everything', () async {
    SharedPreferences.setMockInitialValues({
      'favorites': ['alphabet:A'],
      'bestScores': '{"picture:alphabet": 80, "speedrun:words": 3}',
      'stats': '{"quizzes": 2}',
      'activeDays': ['2026-10-01'],
    });
    final data = UserData.instance;
    await data.init(await SharedPreferences.getInstance());

    data.merge({
      'favorites': ['word:MAKAN'],
      'learned': ['alphabet:B'],
      'bestScores': {'picture:alphabet': 60, 'speedrun:words': 9},
      'stats': {'quizzes': 5, 'recognitions': 1},
      'activeDays': ['2026-10-02'],
      'history': [
        {'sign': 'alphabet:A', 'conf': 0.9, 't': 1000},
      ],
    });

    expect(data.favorites, {'alphabet:A', 'word:MAKAN'});
    expect(data.learned, {'alphabet:B'});
    expect(data.bestScore('picture:alphabet'), 80);
    expect(data.speedRunBestWords, 9);
    expect(data.stat('quizzes'), 5);
    expect(data.stat('recognitions'), 1);
    expect(data.history, hasLength(1));

    // Merging the same data twice doesn't duplicate history.
    data.merge(data.toJson());
    expect(data.history, hasLength(1));

    // Survives a restart (saved to prefs).
    await data.init(await SharedPreferences.getInstance());
    expect(data.favorites, {'alphabet:A', 'word:MAKAN'});

    data.clear();
    expect(data.favorites, isEmpty);
    expect(data.toJson()['bestScores'], isEmpty);
  });

  test('XP: earned by learning, quizzes and runs; summed per week; merged per day', () async {
    SharedPreferences.setMockInitialValues({});
    final data = UserData.instance;
    await data.init(await SharedPreferences.getInstance());
    const sign = Sign(label: 'A', mode: SignMode.alphabet, malay: 'A', english: 'A', image: '');

    data.markLearned(sign); // first activity today (+5) and a new sign (+10)
    data.markLearned(sign); // already learned: nothing
    expect(data.xpToday, UserData.xpDailyVisit + UserData.xpLearnSign);

    data.recordScore('picture:alphabet', 80); // +13
    data.recordSpeedRun(words: 4, topSpeedTenths: 20); // +8
    data.recordSpellRun(words: 2, letters: 8); // +6
    expect(data.xpToday, 15 + 13 + 8 + 6);
    expect(data.weekXp, data.xpToday);

    // A day from long ago counts in total but not this week.
    data.merge({
      'xpDays': {'2020-01-01': 100},
    });
    // Merging the same days again keeps the higher value, never adds.
    data.merge(data.toJson());
    expect(data.totalXp, 42 + 100);
    expect(data.weekXp, 42);

    data.clear();
    expect(data.totalXp, 0);
  });
}
