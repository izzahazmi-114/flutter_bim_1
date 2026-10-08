import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/account.dart';
import '../services/classes.dart';
import '../services/leaderboard.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/user_avatar.dart';
import 'lesson_screen.dart';
import 'login_screen.dart';

const _green = Color(0xFF16A34A);
const _teal = Color(0xFF0D9488);
const _gradient = LinearGradient(colors: [_green, _teal], begin: Alignment.topLeft, end: Alignment.bottomRight);

/// What went wrong, in words: the server's own message when there is one.
String _errorText(Object e) {
  debugPrint('Classes: $e');
  if (e is PostgrestException) return e.message;
  if (e is AuthException) return e.message;
  final text = '$e';
  return text.contains('SocketException') || text.contains('ClientException')
      ? 'No internet connection.'
      : 'Something went wrong ($text).';
}

String _date(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]}';
}

/// Classrooms: join a class with a code, or create one as a teacher.
class ClassesScreen extends StatefulWidget {
  const ClassesScreen({super.key});

  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  final _codeField = TextEditingController();
  Future<List<SchoolClass>>? _classes;
  bool _busy = false;
  String? _joinError;

  @override
  void initState() {
    super.initState();
    if (Account.instance.signedIn) _classes = Classes.mine();
  }

  @override
  void dispose() {
    _codeField.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final next = Classes.mine();
    setState(() => _classes = next);
    await next.then((_) {}, onError: (_) {});
  }

  Future<void> _open(String id) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClassScreen(classId: id)));
    if (mounted) _refresh();
  }

  Future<void> _join() async {
    final code = _codeField.text.trim().toUpperCase();
    if (code.length != 6) {
      setState(() => _joinError = 'Class codes have 6 letters and numbers');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Join this class?'),
        content: const Text(
          'Your teacher will see your name, the signs you\'ve learned, your XP and your streak.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Join')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      _busy = true;
      _joinError = null;
    });
    try {
      final id = await Classes.join(code);
      _codeField.clear();
      if (mounted) await _open(id);
    } on PostgrestException catch (e) {
      setState(() => _joinError = e.message);
    } catch (_) {
      setState(() => _joinError = 'Could not join. Check your internet connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final name = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New class'),
        content: TextField(
          controller: name,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Class name', hintText: 'e.g. Tahun 4 Bestari'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Create')),
        ],
      ),
    );
    final text = name.text.trim();
    name.dispose();
    if (ok != true || text.isEmpty) return;
    setState(() => _busy = true);
    try {
      final id = await Classes.create(text);
      if (mounted) await _open(id);
    } on PostgrestException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('Could not create the class. Check your internet connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🏫 Classes')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Account.instance,
          builder: (context, _) {
            if (!Account.instance.signedIn) return _loginPrompt(context);
            _classes ??= Classes.mine();
            return RefreshIndicator(onRefresh: _refresh, child: _body(context));
          },
        ),
      ),
    );
  }

  Widget _loginPrompt(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Center(child: Mascot(size: 110, mood: MascotMood.happy, outfit: 'bowtie')),
        const SizedBox(height: 12),
        Text(
          'Log in to join a class',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        const Text(
          'Teachers create classes and set signs to learn; students join with the class code.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),
        GlowButton(
          label: 'Log in',
          icon: Icons.login_rounded,
          colors: const [_green, _teal],
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
        ),
      ],
    );
  }

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: _gradient, borderRadius: BorderRadius.circular(24)),
          child: Row(
            children: [
              const Mascot(size: 90, mood: MascotMood.happy, outfit: 'bowtie'),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Learn together',
                      style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      'Join your class with the code from your teacher, and see what to learn next.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.92)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _codeField,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                maxLength: 6,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
                  TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
                ],
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 5),
                decoration: InputDecoration(
                  hintText: 'Class code',
                  hintStyle: const TextStyle(fontSize: 15, letterSpacing: 0, fontWeight: FontWeight.w600),
                  counterText: '',
                  errorText: _joinError,
                  errorMaxLines: 2,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onSubmitted: (_) => _join(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 58,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _green,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _busy ? null : _join,
                child: const Text('Join', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.add_rounded),
            label: const Text('I\'m a teacher: create a class'),
          ),
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<SchoolClass>>(
          future: _classes,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            }
            if (snap.hasError) {
              return const Text(
                'Couldn\'t load your classes. Pull down to try again.\n'
                '(supabase/017_shop_friends_classes.sql may not be set up yet.)',
              );
            }
            final classes = snap.data!;
            if (classes.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text('No classes yet.', textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
              );
            }
            final teaching = classes.where((c) => c.teaching).toList();
            final joined = classes.where((c) => !c.teaching).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (joined.isNotEmpty) ...[
                  Text('My classes', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                  for (final c in joined) _ClassTile(schoolClass: c, onTap: () => _open(c.id)),
                  const SizedBox(height: 12),
                ],
                if (teaching.isNotEmpty) ...[
                  Text('Teaching', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                  for (final c in teaching) _ClassTile(schoolClass: c, onTap: () => _open(c.id)),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ClassTile extends StatelessWidget {
  const _ClassTile({required this.schoolClass, required this.onTap});

  final SchoolClass schoolClass;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = schoolClass;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(gradient: _gradient, borderRadius: BorderRadius.circular(12)),
          child: Text(c.teaching ? '🧑‍🏫' : '🎒', style: const TextStyle(fontSize: 22)),
        ),
        title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(c.teaching ? 'Code ${c.code}' : 'Teacher: ${c.teacherName}'),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

/// One class: for the teacher, the code, assignments and every student's
/// progress; for a student, their assignments and the class this week.
class ClassScreen extends StatefulWidget {
  const ClassScreen({super.key, required this.classId});

  final String classId;

  @override
  State<ClassScreen> createState() => _ClassScreenState();
}

typedef _ClassData = ({
  SchoolClass schoolClass,
  List<Assignment> assignments,
  List<Sign> signs,
  List<StudentProgress> students,
  List<LeaderboardEntry> classmates,
});

class _ClassScreenState extends State<ClassScreen> {
  late Future<_ClassData> _data = _load();

  Future<_ClassData> _load() async {
    final (schoolClass, assignments, signs) = await (
      Classes.fetch(widget.classId),
      Classes.assignments(widget.classId),
      SignRepository.instance.all(),
    ).wait;
    return (
      schoolClass: schoolClass,
      assignments: assignments,
      signs: signs,
      students: schoolClass.teaching ? await Classes.progress(widget.classId) : const <StudentProgress>[],
      classmates: schoolClass.teaching ? const <LeaderboardEntry>[] : await Classes.classmates(widget.classId),
    );
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _data = next);
    await next.then((_) {}, onError: (_) {});
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 6)));
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      _snack(_errorText(e));
    }
    await _refresh();
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  Future<void> _leaveOrDelete(SchoolClass c) async {
    final ok = c.teaching
        ? await _confirm('Delete ${c.name}?', 'Its assignments are deleted and students leave the class.', 'Delete')
        : await _confirm('Leave ${c.name}?', 'Your teacher won\'t see your progress any more.', 'Leave');
    if (!ok) return;
    try {
      await (c.teaching ? Classes.delete(c.id) : Classes.leave(c.id));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _snack(_errorText(e));
    }
  }

  Future<void> _addAssignment(List<Sign> signs) async {
    final result = await showAssignmentSheet(context, signs);
    if (result == null) return;
    final Assignment added;
    try {
      added = await Classes.addAssignment(
        widget.classId,
        title: result.title,
        mode: result.mode,
        topic: result.topic,
        due: result.due,
      );
    } catch (e) {
      _snack('Couldn\'t add the assignment: ${_errorText(e)}');
      return;
    }
    await _refresh();
    final shown = await _data.then((d) => d.assignments.any((a) => a.id == added.id), onError: (_) => false);
    _snack(shown ? 'Assignment added ✓' : 'Saved, but it couldn\'t be loaded back. Pull down to refresh.');
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ClassData>(
      future: _data,
      builder: (context, snap) {
        final data = snap.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(data?.schoolClass.name ?? 'Class'),
            actions: [
              if (data != null)
                PopupMenuButton<void>(
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      onTap: () => _leaveOrDelete(data.schoolClass),
                      child: Text(data.schoolClass.teaching ? 'Delete class' : 'Leave class'),
                    ),
                  ],
                ),
            ],
          ),
          floatingActionButton: data != null && data.schoolClass.teaching
              ? FloatingActionButton.extended(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  onPressed: () => _addAssignment(data.signs),
                  icon: const Icon(Icons.add_task_rounded),
                  label: const Text('Assignment'),
                )
              : null,
          body: snap.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : snap.hasError
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text("Couldn't load the class.\nCheck your internet connection.", textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _refresh, child: const Text('Try again')),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: data!.schoolClass.teaching ? _teacher(context, data) : _student(context, data),
                ),
        );
      },
    );
  }

  // ---- Teacher -------------------------------------------------------------------

  Widget _teacher(BuildContext context, _ClassData data) {
    final theme = Theme.of(context);
    final c = data.schoolClass;
    final students = data.students;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: _gradient, borderRadius: BorderRadius.circular(24)),
          child: Column(
            children: [
              const Text(
                'Class code',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
              ),
              Text(
                c.code,
                style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w900, letterSpacing: 6),
              ),
              Text(
                'Students join in Profile → Classes',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _green),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: c.code));
                  _snack('Code ${c.code} copied');
                },
                icon: const Icon(Icons.copy_rounded),
                label: Text('Copy · ${students.length} student${students.length == 1 ? '' : 's'}'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Assignments', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
        if (data.assignments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No assignments yet. Tap "Assignment" to set signs to learn.'),
          ),
        for (final a in data.assignments)
          _AssignmentCard(
            assignment: a,
            // How many students finished it.
            done: students.where((s) {
              final (d, t) = a.progress(data.signs, s.learned);
              return t > 0 && d == t;
            }).length,
            total: students.length,
            countsStudents: true,
            onDelete: () async {
              if (await _confirm('Delete "${a.title}"?', 'Students won\'t see it any more.', 'Delete')) {
                await _run(() => Classes.deleteAssignment(a.id));
              }
            },
          ),
        const SizedBox(height: 16),
        Text('Students', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
        if (students.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No students yet. Share the class code above.'),
          ),
        for (final s in students)
          _StudentTile(
            student: s,
            percent: _overall(data, s),
            onTap: () => _showStudent(data, s),
            onRemove: () async {
              if (await _confirm('Remove ${s.name}?', 'They can join again with the class code.', 'Remove')) {
                await _run(() => Classes.removeStudent(c.id, s.userId));
              }
            },
          ),
      ],
    );
  }

  /// A student's progress over all assignments (0–100), or null if none.
  int? _overall(_ClassData data, StudentProgress s) {
    var done = 0, total = 0;
    for (final a in data.assignments) {
      final (d, t) = a.progress(data.signs, s.learned);
      done += d;
      total += t;
    }
    return total == 0 ? null : (done * 100 / total).round();
  }

  void _showStudent(_ClassData data, StudentProgress s) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  UserAvatar(name: s.name, url: s.avatarUrl, frame: s.frame, size: 56),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                        Text(
                          '🔥 ${s.streak}-day streak · ⭐ ${s.weekXp} XP this week · ${s.totalXp} XP in all',
                        ),
                        Text('📚 ${s.learned.length} signs learned'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final a in data.assignments)
                () {
                  final (d, t) = a.progress(data.signs, s.learned);
                  return _AssignmentCard(assignment: a, done: d, total: t);
                }(),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Student -------------------------------------------------------------------

  Widget _student(BuildContext context, _ClassData data) {
    final theme = Theme.of(context);
    final learned = UserData.instance.learned;
    final me = Account.instance.user?.id;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: _gradient, borderRadius: BorderRadius.circular(24)),
          child: Row(
            children: [
              const Text('🎒', style: TextStyle(fontSize: 40)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.schoolClass.name,
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      'Teacher: ${data.schoolClass.teacherName}',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.92)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('To learn', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
        if (data.assignments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Nothing set yet — your teacher will add assignments here.'),
          ),
        for (final a in data.assignments)
          () {
            final (d, t) = a.progress(data.signs, learned);
            return _AssignmentCard(
              assignment: a,
              done: d,
              total: t,
              onPractise: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => LessonScreen(mode: a.mode, topic: a.topic)),
                );
                if (mounted) setState(() {});
              },
            );
          }(),
        const SizedBox(height: 16),
        Text('This week in class', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        for (final (i, m) in data.classmates.indexed)
          Card(
            margin: const EdgeInsets.only(bottom: 6),
            color: m.userId == me ? _green.withValues(alpha: 0.1) : null,
            child: ListTile(
              leading: SizedBox(
                width: 80,
                child: Row(
                  children: [
                    SizedBox(width: 26, child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w900))),
                    UserAvatar(name: m.name, url: m.avatarUrl, frame: m.frame, size: 40),
                  ],
                ),
              ),
              title: Text(m.userId == me ? '${m.name} (you)' : m.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('🔥 ${m.streak} · 📚 ${m.learned} signs'),
              trailing: Text('${m.weekXp} XP', style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
      ],
    );
  }
}

/// An assignment with a progress bar: the student's signs (or, for the
/// teacher, how many students finished).
class _AssignmentCard extends StatelessWidget {
  const _AssignmentCard({
    required this.assignment,
    required this.done,
    required this.total,
    this.countsStudents = false,
    this.onPractise,
    this.onDelete,
  });

  final Assignment assignment;
  final int done;
  final int total;
  final bool countsStudents;
  final VoidCallback? onPractise;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = assignment;
    final finished = total > 0 && done == total;
    final due = a.due;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(finished ? '✅' : '📝', style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      Text(
                        [
                          a.topic ?? a.mode.title,
                          if (due != null) 'due ${_date(due)}',
                        ].join(' · '),
                        style: TextStyle(
                          color: a.overdue && !finished ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: a.overdue && !finished ? FontWeight.w800 : null,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onDelete != null)
                  IconButton(tooltip: 'Delete', onPressed: onDelete, icon: const Icon(Icons.delete_outline_rounded)),
                if (onPractise != null && !finished)
                  FilledButton.tonal(onPressed: onPractise, child: const Text('Practise')),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0 : done / total,
                      minHeight: 8,
                      color: finished ? _green : _teal,
                      backgroundColor: _teal.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  countsStudents ? '$done/$total done' : '$done/$total signs',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({required this.student, required this.percent, required this.onTap, required this.onRemove});

  final StudentProgress student;
  final int? percent;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = student;
    final seen = s.lastSeen;
    final days = seen == null ? null : DateTime.now().difference(seen).inDays;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: onRemove,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              UserAvatar(name: s.name, url: s.avatarUrl, frame: s.frame, size: 44),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name, style: const TextStyle(fontWeight: FontWeight.w900)),
                    Text(
                      '🔥 ${s.streak} · ⭐ ${s.weekXp} XP this week · '
                      '${days == null ? 'not seen yet' : days == 0 ? 'active today' : '$days d ago'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (percent != null)
                SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: percent! / 100,
                        strokeWidth: 4,
                        color: percent == 100 ? _green : _teal,
                        backgroundColor: _teal.withValues(alpha: 0.15),
                      ),
                      Text('$percent%', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef NewAssignment = ({String title, SignMode mode, String? topic, DateTime? due});

/// Teacher: asks which signs to set (null if closed without setting).
Future<NewAssignment?> showAssignmentSheet(BuildContext context, List<Sign> signs) =>
    showModalBottomSheet<NewAssignment>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _AssignmentSheet(signs: signs),
    );

/// Teacher: pick signs to learn (a category, maybe one topic) and a due date.
class _AssignmentSheet extends StatefulWidget {
  const _AssignmentSheet({required this.signs});

  final List<Sign> signs;

  @override
  State<_AssignmentSheet> createState() => _AssignmentSheetState();
}

class _AssignmentSheetState extends State<_AssignmentSheet> {
  SignMode _mode = SignMode.alphabet;
  String? _topic;
  DateTime? _due;
  final _title = TextEditingController();
  bool _titleEdited = false;

  List<String> get _topics => {
    for (final s in widget.signs)
      if (s.mode == _mode && (s.topic?.trim() ?? '').isNotEmpty) s.topicTitle,
  }.toList()..sort();

  String get _autoTitle => 'Learn ${_topic ?? _mode.title} signs';

  int get _count => widget.signs.where((s) => s.mode == _mode && (_topic == null || s.topicTitle == _topic)).length;

  @override
  void initState() {
    super.initState();
    _title.text = _autoTitle;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _update(VoidCallback change) {
    setState(change);
    if (!_titleEdited) _title.text = _autoTitle;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topics = _topics;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'New assignment',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              const Text('Signs to learn', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in SignMode.values)
                    ChoiceChip(
                      label: Text(m.title),
                      selected: _mode == m,
                      onSelected: (_) => _update(() {
                        _mode = m;
                        _topic = null;
                      }),
                    ),
                ],
              ),
              if (topics.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text('Topic', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _topic == null,
                      onSelected: (_) => _update(() => _topic = null),
                    ),
                    for (final t in topics)
                      ChoiceChip(label: Text(t), selected: _topic == t, onSelected: (_) => _update(() => _topic = t)),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Text('$_count signs', style: theme.textTheme.bodySmall),
              const SizedBox(height: 10),
              TextField(
                controller: _title,
                maxLength: 80,
                onChanged: (_) => _titleEdited = true,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_rounded),
                title: Text(_due == null ? 'No due date' : 'Due ${_date(_due!)}'),
                trailing: _due == null
                    ? const Icon(Icons.chevron_right_rounded)
                    : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _due = null)),
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    firstDate: now,
                    lastDate: now.add(const Duration(days: 365)),
                    initialDate: _due ?? now.add(const Duration(days: 7)),
                  );
                  if (picked != null) setState(() => _due = picked);
                },
              ),
              const SizedBox(height: 8),
              GlowButton(
                label: 'Set assignment',
                icon: Icons.add_task_rounded,
                colors: const [_green, _teal],
                onPressed: _count == 0
                    ? null
                    : () => Navigator.of(context).pop((
                        title: _title.text.trim().isEmpty ? _autoTitle : _title.text.trim(),
                        mode: _mode,
                        topic: _topic,
                        due: _due,
                      )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
