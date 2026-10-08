import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/shop_item.dart';
import 'user_data.dart';

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.userId,
    required this.name,
    required this.xp,
    this.avatarUrl,
    this.frame,
    this.streak = 0,
    this.learned = 0,
    this.weekXp = 0,
    this.totalXp = 0,
  });

  /// From a `leaderboard` row; [xp] is this week's or all-time XP.
  factory LeaderboardEntry.fromRow(Map<String, dynamic> r, {bool weekly = true}) {
    final thisWeek = r['week_start'] == UserData.weekStartKey;
    final weekXp = thisWeek ? (r['week_xp'] as int? ?? 0) : 0;
    final totalXp = r['total_xp'] as int? ?? 0;
    return LeaderboardEntry(
      userId: r['user_id'] as String,
      name: r['name'] as String,
      xp: weekly ? weekXp : totalXp,
      avatarUrl: r['avatar_url'] as String?,
      frame: r['frame'] as String?,
      streak: r['streak'] as int? ?? 0,
      learned: r['learned'] as int? ?? 0,
      weekXp: weekXp,
      totalXp: totalXp,
    );
  }

  final String userId;
  final String name;
  final int xp;
  final String? avatarUrl;

  /// Avatar frame bought in the shop (017_shop_friends_classes.sql).
  final String? frame;
  final int streak;
  final int learned;
  final int weekXp;
  final int totalXp;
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
    return [for (final r in rows) LeaderboardEntry.fromRow(r, weekly: weekly)];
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
      // Columns from 017_shop_friends_classes.sql.
      'frame': data.worn(ShopKind.frame)?.id,
      'streak': data.streak,
      'learned': data.learned.length,
    };
  }
}
