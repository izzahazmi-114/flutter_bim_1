import 'package:supabase_flutter/supabase_flutter.dart';

import 'user_data.dart';

class LeaderboardEntry {
  const LeaderboardEntry({required this.userId, required this.name, required this.xp, this.avatarUrl});

  final String userId;
  final String name;
  final int xp;
  final String? avatarUrl;
}

/// Reads the `leaderboard` table (supabase/009_leaderboard.sql). Each
/// player's own row is written by ProgressSync along with their progress.
class Leaderboard {
  Leaderboard._();

  static const size = 50;

  static SupabaseClient get _client => Supabase.instance.client;

  /// Top players this week (since Monday) or of all time.
  static Future<List<LeaderboardEntry>> top({required bool weekly}) async {
    final xpColumn = weekly ? 'week_xp' : 'total_xp';
    var query = _client.from('leaderboard').select('*').gt(xpColumn, 0);
    if (weekly) query = query.eq('week_start', UserData.weekStartKey);
    final rows = await query.order(xpColumn, ascending: false).limit(size);
    return [
      for (final r in rows)
        LeaderboardEntry(
          userId: r['user_id'] as String,
          name: r['name'] as String,
          xp: r[xpColumn] as int,
          avatarUrl: r['avatar_url'] as String?,
        ),
    ];
  }

  /// Position of a player with [xp] (1 = first), counting everyone ahead.
  static Future<int> rankOf(int xp, {required bool weekly}) async {
    final xpColumn = weekly ? 'week_xp' : 'total_xp';
    var query = _client.from('leaderboard').count().gt(xpColumn, xp);
    if (weekly) query = query.eq('week_start', UserData.weekStartKey);
    return await query + 1;
  }

  /// The row ProgressSync saves for the signed-in player.
  static Map<String, dynamic> rowFor(String userId, String name, String? avatarUrl) {
    final data = UserData.instance;
    return {
      'user_id': userId,
      'name': name.length > 40 ? name.substring(0, 40) : name,
      'week_start': UserData.weekStartKey,
      'week_xp': data.weekXp,
      'total_xp': data.totalXp,
      'avatar_url': avatarUrl,
    };
  }
}
