import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import 'account.dart';
import 'leaderboard.dart';
import 'user_data.dart';

/// A class: made by a teacher, joined by students with its code.
class SchoolClass {
  const SchoolClass({
    required this.id,
    required this.name,
    required this.code,
    required this.teacherId,
    required this.teacherName,
  });

  factory SchoolClass.fromRow(Map<String, dynamic> r) => SchoolClass(
    id: r['id'] as String,
    name: r['name'] as String,
    code: r['code'] as String,
    teacherId: r['teacher'] as String,
    teacherName: r['teacher_name'] as String,
  );

  final String id;
  final String name;
  final String code;
  final String teacherId;
  final String teacherName;

  /// The signed-in user teaches this class.
  bool get teaching => teacherId == Account.instance.user?.id;
}

/// "Learn the [mode] signs (of [topic])", maybe by [due].
class Assignment {
  const Assignment({required this.id, required this.title, required this.mode, this.topic, this.due});

  factory Assignment.fromRow(Map<String, dynamic> r) => Assignment(
    id: r['id'] as String,
    title: r['title'] as String,
    mode: SignMode.values.byName(r['category'] as String),
    topic: r['topic'] as String?,
    due: r['due'] == null ? null : DateTime.parse(r['due'] as String),
  );

  final String id;
  final String title;
  final SignMode mode;
  final String? topic;
  final DateTime? due;

  /// The signs to learn, out of [all].
  List<Sign> signs(List<Sign> all) => [
    for (final s in all)
      if (s.mode == mode && (topic == null || s.topicTitle == topic)) s,
  ];

  /// How many of its signs are in [learned] (sign keys), out of how many.
  (int done, int total) progress(List<Sign> all, Set<String> learned) {
    final target = signs(all);
    return (target.where((s) => learned.contains(s.key)).length, target.length);
  }

  bool get overdue {
    final d = due;
    if (d == null) return false;
    final now = DateTime.now();
    return d.isBefore(DateTime(now.year, now.month, now.day));
  }
}

/// A student's progress, as the teacher sees it.
class StudentProgress {
  const StudentProgress({
    required this.userId,
    required this.name,
    required this.learned,
    this.avatarUrl,
    this.frame,
    this.weekXp = 0,
    this.totalXp = 0,
    this.streak = 0,
    this.lastSeen,
  });

  factory StudentProgress.fromRow(Map<String, dynamic> r) => StudentProgress(
    userId: r['user_id'] as String,
    name: r['name'] as String,
    avatarUrl: r['avatar_url'] as String?,
    frame: r['frame'] as String?,
    // Last week's XP doesn't count for this week.
    weekXp: r['week_start'] == UserData.weekStartKey ? r['week_xp'] as int? ?? 0 : 0,
    totalXp: r['total_xp'] as int? ?? 0,
    streak: r['streak'] as int? ?? 0,
    learned: {for (final k in (r['learned'] as List? ?? const [])) k as String},
    lastSeen: r['last_seen'] == null ? null : DateTime.parse(r['last_seen'] as String).toLocal(),
  );

  final String userId;
  final String name;
  final String? avatarUrl;
  final String? frame;
  final int weekXp;
  final int totalXp;
  final int streak;
  final Set<String> learned;
  final DateTime? lastSeen;
}

/// Classrooms in Supabase (supabase/017_shop_friends_classes.sql).
class Classes {
  Classes._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// Classes the user teaches or is in, newest first.
  static Future<List<SchoolClass>> mine() async {
    final rows = await _db.from('classes').select().order('created_at', ascending: false);
    return [for (final r in rows) SchoolClass.fromRow(r)];
  }

  static Future<SchoolClass> fetch(String id) async =>
      SchoolClass.fromRow(await _db.from('classes').select().eq('id', id).single());

  /// Creates a class taught by the user; returns its id.
  static Future<String> create(String name) async {
    final rows = await _db.rpc('create_class', params: {'p_name': name, 'p_teacher_name': Account.instance.name});
    return ((rows as List).first as Map)['id'] as String;
  }

  /// Joins a class by code; returns its id. Throws [PostgrestException]
  /// with a readable message for a wrong code.
  static Future<String> join(String code) async =>
      await _db.rpc('join_class', params: {'p_code': code, 'p_name': Account.instance.name}) as String;

  static Future<void> leave(String classId) =>
      _db.from('class_members').delete().eq('class_id', classId).eq('user_id', Account.instance.user!.id);

  /// Teacher: removes a student.
  static Future<void> removeStudent(String classId, String userId) =>
      _db.from('class_members').delete().eq('class_id', classId).eq('user_id', userId);

  /// Teacher: deletes the class (and its assignments and members).
  static Future<void> delete(String classId) => _db.from('classes').delete().eq('id', classId);

  static Future<List<Assignment>> assignments(String classId) async {
    final rows = await _db
        .from('class_assignments')
        .select()
        .eq('class_id', classId)
        .order('created_at', ascending: false);
    return [for (final r in rows) Assignment.fromRow(r)];
  }

  /// Teacher: sets signs to learn; returns the saved assignment.
  static Future<Assignment> addAssignment(
    String classId, {
    required String title,
    required SignMode mode,
    String? topic,
    DateTime? due,
  }) async {
    final row = await _db
        .from('class_assignments')
        .insert({
          'class_id': classId,
          'title': title,
          'category': mode.name,
          'topic': topic,
          'due': due == null
              ? null
              : '${due.year}-${due.month.toString().padLeft(2, '0')}-${due.day.toString().padLeft(2, '0')}',
        })
        .select()
        .single();
    return Assignment.fromRow(row);
  }

  static Future<void> deleteAssignment(String id) => _db.from('class_assignments').delete().eq('id', id);

  /// Teacher: every student's progress.
  static Future<List<StudentProgress>> progress(String classId) async {
    final rows = await _db.rpc('class_progress', params: {'p_class': classId}) as List;
    return [for (final r in rows) StudentProgress.fromRow((r as Map).cast<String, dynamic>())];
  }

  /// Student: classmates with their XP this week, most first.
  static Future<List<LeaderboardEntry>> classmates(String classId) async {
    final members = await _db.from('class_members').select('user_id, name').eq('class_id', classId);
    final ids = [for (final m in members) m['user_id'] as String];
    if (ids.isEmpty) return [];
    final rows = await _db.from('leaderboard').select().inFilter('user_id', ids);
    final byId = {for (final r in rows) r['user_id'] as String: LeaderboardEntry.fromRow(r)};
    final list = [
      for (final m in members)
        byId[m['user_id']] ?? LeaderboardEntry(userId: m['user_id'] as String, name: m['name'] as String, xp: 0),
    ]..sort((a, b) => b.weekXp.compareTo(a.weekXp));
    return list;
  }

  /// Puts the user's new name on their classes (teacher or student).
  static Future<void> updateMyName() => _db.rpc('update_my_class_name', params: {'p_name': Account.instance.name});
}
