import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/achievement.dart';
import '../models/sign.dart';
import 'sign_repository.dart';
import 'user_data.dart';

/// A badge tier the user just reached, waiting to be celebrated.
typedef Unlock = ({Achievement achievement, int level});

/// Works out badge progress from [UserData] and notices new unlocks.
/// Unlocked levels are saved so each tier is celebrated only once.
class Achievements extends ChangeNotifier {
  Achievements._();

  static final Achievements instance = Achievements._();

  late SharedPreferences _prefs;
  List<Sign> _signs = const [];
  List<Achievement> _all = const [];
  Map<String, int> _levels = {};
  final _pending = <Unlock>[];

  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    final saved = prefs.getString('achievements');
    _levels = (jsonDecode(saved ?? '{}') as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
    UserData.instance.addListener(_check);
    // Signs load in the background; badges appear once they're ready.
    // On the very first run, badges already earned are saved quietly
    // instead of popping up one after another.
    SignRepository.instance.all().then((signs) {
      _signs = signs;
      _check(celebrate: saved != null);
    });
  }

  /// All badges with current progress (empty until signs have loaded).
  List<Achievement> get all => _all;

  int get unlockedCount => _all.where((a) => levelOf(a) > 0).length;

  /// Next unlock to celebrate, if any. Call [takePending] after showing it.
  Unlock? get pending => _pending.firstOrNull;

  void takePending() {
    if (_pending.isNotEmpty) _pending.removeAt(0);
  }

  void _check({bool celebrate = true}) {
    if (_signs.isEmpty) return;
    _all = Achievement.all(UserData.instance, _signs);
    var changed = false;
    for (final a in _all) {
      final before = _levels[a.id] ?? 0;
      // Levels never go down (e.g. un-favoriting keeps the Collector badge).
      if (a.level > before) {
        _levels[a.id] = a.level;
        changed = true;
        if (celebrate) _pending.add((achievement: a, level: a.level));
      }
    }
    if (changed || !_prefs.containsKey('achievements')) _prefs.setString('achievements', jsonEncode(_levels));
    notifyListeners();
  }

  /// Saved tier per badge id, for syncing to the user's account.
  Map<String, int> get levels => Map.unmodifiable(_levels);

  /// Takes the higher tier of each badge from [levels], without celebrating.
  /// Call before [UserData.merge], so badges already earned on the account
  /// don't pop up again.
  void mergeLevels(Map<String, int> levels) {
    levels.forEach((k, v) => _levels[k] = max(v, _levels[k] ?? v));
    _prefs.setString('achievements', jsonEncode(_levels));
  }

  /// Forgets every saved tier (after logging out).
  void clear() {
    _levels.clear();
    _pending.clear();
    _prefs.setString('achievements', jsonEncode(_levels));
  }

  /// Highest tier ever reached, which can be above the current progress.
  int levelOf(Achievement a) => max(a.level, min(_levels[a.id] ?? 0, a.targets.length));
}
