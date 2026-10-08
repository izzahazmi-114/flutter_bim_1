import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sign_mode.dart';
import 'account.dart';
import 'duel_service.dart';
import 'leaderboard.dart';

enum FriendStatus { friends, incoming, outgoing }

/// Someone on the friends list, or a request either way. [profile] is their
/// leaderboard row (name, picture, frame, streak, XP), if they have one yet.
class Friend {
  const Friend({required this.userId, required this.status, this.profile});

  final String userId;
  final FriendStatus status;
  final LeaderboardEntry? profile;

  String get name => profile?.name ?? 'Friend';
}

/// A friend's challenge to a duel the user hasn't joined yet.
class DuelInvite {
  const DuelInvite({
    required this.duelId,
    required this.code,
    required this.game,
    required this.mode,
    required this.fromName,
    this.fromAvatar,
  });

  factory DuelInvite.fromRow(Map<String, dynamic> r) => DuelInvite(
    duelId: r['duel_id'] as String,
    code: r['code'] as String,
    game: DuelGame.values.asNameMap()[r['game']] ?? DuelGame.quiz,
    mode: SignMode.values.asNameMap()[r['category']] ?? SignMode.alphabet,
    fromName: r['from_name'] as String,
    fromAvatar: r['from_avatar'] as String?,
  );

  final String duelId;
  final String code;
  final DuelGame game;
  final SignMode mode;
  final String fromName;
  final String? fromAvatar;
}

/// Friends and challenges in Supabase (supabase/017_shop_friends_classes.sql).
/// Requests and changes go through database functions that check who asks.
class Friends {
  Friends._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// The user's 6-character friend code (made on first use).
  static Future<String> myCode() async => await _db.rpc('my_friend_code') as String;

  /// Asks the owner of [code] to be friends. Returns true if that made you
  /// friends at once (they had already asked you). Throws
  /// [PostgrestException] with a readable message for a wrong code.
  static Future<bool> add(String code) async => await _db.rpc('send_friend_request', params: {'p_code': code}) == 'accepted';

  static Future<void> respond(String fromUser, {required bool accept}) =>
      _db.rpc('respond_friend_request', params: {'p_from': fromUser, 'p_accept': accept});

  /// Unfriends, or cancels/declines a request.
  static Future<void> remove(String otherUser) => _db.rpc('remove_friend', params: {'p_other': otherUser});

  /// Friends and requests, friends first (most XP this week first).
  static Future<List<Friend>> list() async {
    final me = Account.instance.user?.id;
    final rows = await _db.from('friendships').select();
    final others = <String, FriendStatus>{
      for (final r in rows)
        if (r['requester'] == me)
          r['addressee'] as String: r['status'] == 'accepted' ? FriendStatus.friends : FriendStatus.outgoing
        else
          r['requester'] as String: r['status'] == 'accepted' ? FriendStatus.friends : FriendStatus.incoming,
    };
    if (others.isEmpty) return [];
    final profiles = await _db.from('leaderboard').select().inFilter('user_id', others.keys.toList());
    final byId = {for (final p in profiles) p['user_id'] as String: LeaderboardEntry.fromRow(p)};
    final list = [
      for (final MapEntry(key: id, value: status) in others.entries)
        Friend(userId: id, status: status, profile: byId[id]),
    ];
    list.sort((a, b) {
      if (a.status != b.status) return a.status.index.compareTo(b.status.index);
      return (b.profile?.weekXp ?? 0).compareTo(a.profile?.weekXp ?? 0);
    });
    return list;
  }

  /// Challenges [friend] to [duel] (created by the user).
  static Future<void> invite(String duelId, String friend) =>
      _db.rpc('invite_to_duel', params: {'p_duel': duelId, 'p_friend': friend});

  /// Open challenges from friends.
  static Future<List<DuelInvite>> invites() async {
    final rows = await _db.rpc('my_duel_invites') as List;
    return [for (final r in rows) DuelInvite.fromRow((r as Map).cast<String, dynamic>())];
  }

  /// Turns down a challenge.
  static Future<void> dismiss(String duelId) =>
      _db.from('duel_invites').delete().eq('duel_id', duelId).eq('to_user', Account.instance.user!.id);
}
