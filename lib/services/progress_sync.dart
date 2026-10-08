import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account.dart';
import 'achievements.dart';
import 'leaderboard.dart';
import 'user_data.dart';

/// Keeps [UserData] and badge levels in the signed-in user's
/// `user_progress` row (supabase/008_user_progress.sql), and their name and
/// XP on the leaderboard (009_leaderboard.sql).
///
/// The phone stays the working copy, so everything works offline:
/// - on login (or app start while logged in) the account's progress is
///   merged into the phone's, then the result is uploaded. A guest's progress
///   is kept and joins the account; another account's progress is replaced.
/// - every change is uploaded a few seconds later.
/// - on logout the phone is cleared back to a fresh guest.
class ProgressSync {
  ProgressSync._();

  static final ProgressSync instance = ProgressSync._();

  /// Id of the user whose progress is on the phone (missing = guest).
  static const _ownerKey = 'progressOwner';
  static const _pushDelay = Duration(seconds: 3);

  final _client = Supabase.instance.client;
  late SharedPreferences _prefs;

  /// User whose account has been merged in this session; uploads wait until
  /// then, so an offline start can't overwrite the account with less.
  String? _syncedUser;
  bool _pulling = false;
  bool _applying = false;
  Timer? _pushTimer;

  void init(SharedPreferences prefs) {
    _prefs = prefs;
    UserData.instance.addListener(scheduleUpload);
    Achievements.instance.addListener(scheduleUpload);
    // Also fires once at start with the saved session.
    _client.auth.onAuthStateChange.listen(_onAuth);
  }

  void _onAuth(AuthState state) {
    if (state.event == AuthChangeEvent.signedOut) {
      _pushTimer?.cancel();
      _syncedUser = null;
      if (_prefs.containsKey(_ownerKey)) {
        _apply(() {
          Achievements.instance.clear();
          UserData.instance.clear();
        });
        _prefs.remove(_ownerKey);
      }
      return;
    }
    final user = state.session?.user;
    if (user != null && user.id != _syncedUser) _pull(user.id);
  }

  Future<void> _pull(String userId) async {
    if (_pulling) return;
    _pulling = true;
    try {
      final row = await _client.from('user_progress').select('data').eq('user_id', userId).maybeSingle();
      final data = (row?['data'] as Map?)?.cast<String, dynamic>() ?? {};
      final owner = _prefs.getString(_ownerKey);
      _apply(() {
        if (owner != null && owner != userId) {
          Achievements.instance.clear();
          UserData.instance.clear();
        }
        final levels = (data['achievements'] as Map?) ?? const {};
        Achievements.instance.mergeLevels(levels.map((k, v) => MapEntry(k as String, (v as num).toInt())));
        UserData.instance.merge(data);
      });
      await _prefs.setString(_ownerKey, userId);
      _syncedUser = userId;
      await _push();
    } catch (e) {
      // Offline or table missing: keep working locally, retry on the next change.
      debugPrint('ProgressSync: could not load progress ($e)');
    } finally {
      _pulling = false;
    }
  }

  /// Runs [change] without scheduling an upload for it.
  void _apply(VoidCallback change) {
    _applying = true;
    try {
      change();
    } finally {
      _applying = false;
    }
  }

  /// Uploads progress and the leaderboard row a few seconds from now.
  void scheduleUpload() {
    if (_applying || _client.auth.currentUser == null) return;
    _pushTimer?.cancel();
    _pushTimer = Timer(_pushDelay, () {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) return;
      userId == _syncedUser ? _push() : _pull(userId);
    });
  }

  /// Drops a waiting upload (the account is being deleted).
  void cancelUpload() => _pushTimer?.cancel();

  /// Uploads now if an upload is waiting (e.g. before logging out).
  Future<void> flush() async {
    if (_pushTimer?.isActive ?? false) {
      _pushTimer!.cancel();
      await _push();
    }
  }

  Future<void> _push() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId != _syncedUser) return;
    try {
      await _client.from('user_progress').upsert({
        'user_id': userId,
        'data': {...UserData.instance.toJson(), 'achievements': Achievements.instance.levels},
      });
    } catch (e) {
      debugPrint('ProgressSync: could not save progress ($e)');
    }
    // Separate, so progress still saves if the leaderboard table is missing.
    final row = Leaderboard.rowFor(userId, Account.instance.name, Account.instance.avatarUrl);
    // Newer columns may be missing (010_avatars.sql or 017 not run yet):
    // then save without them.
    for (final drop in [<String>[], ['frame', 'streak', 'learned'], ['avatar_url']]) {
      row.removeWhere((k, _) => drop.contains(k));
      try {
        await _client.from('leaderboard').upsert(row);
        return;
      } on PostgrestException catch (e) {
        debugPrint('ProgressSync: could not update leaderboard ($e)');
      } catch (e) {
        debugPrint('ProgressSync: could not update leaderboard ($e)');
        return;
      }
    }
  }
}
