import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/sign.dart';
import '../../models/sign_mode.dart';
import '../../services/sign_repository.dart';
import '../../services/speed_run_words.dart';
import '../../widgets/sign_image.dart';

/// Words used by the fingerspelling Speed Run, including drafts, grouped by
/// difficulty. Add, edit, hide (draft) or delete them.
class ManageSpeedRunWordsScreen extends StatefulWidget {
  const ManageSpeedRunWordsScreen({super.key});

  @override
  State<ManageSpeedRunWordsScreen> createState() => _ManageSpeedRunWordsScreenState();
}

class _ManageSpeedRunWordsScreenState extends State<ManageSpeedRunWordsScreen> {
  static const _table = 'speed_run_words';

  List<Map<String, dynamic>>? _rows;
  String? _error;

  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _db.from(_table).select().order('word', ascending: true);
      setState(() {
        _rows = rows;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = 'Could not load words: $e\n\nHas supabase/005_speed_run_words.sql been run?');
    }
  }

  /// Players get the new list the next time they open the Speed Run.
  void _changed() {
    SpeedRunWords.instance.refresh();
    _load();
  }

  void _toast(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _setPublished(Map<String, dynamic> row, bool published) async {
    try {
      await _db.from(_table).update({'published': published}).eq('id', row['id']);
      _changed();
    } catch (e) {
      _toast('Could not save: $e');
    }
  }

  Future<void> _edit([Map<String, dynamic>? row]) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => _WordDialog(row: row));
    if (saved == true) _changed();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Speed Run words')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Add word'),
        onPressed: rows == null ? null : () => _edit(),
      ),
      body: _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
          : rows == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 88),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text(
                      'Runs start with short words and move to longer ones as they speed up. '
                      'Turn a word off to hide it without deleting it.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  for (final group in WordLength.values) ...[
                    () {
                      final list = rows.where((r) => WordLength.of(r['word'] as String) == group).toList();
                      final live = list.where((r) => r['published'] as bool).length;
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${group.title} · $live in game', style: theme.textTheme.titleMedium),
                            Text(group.description, style: theme.textTheme.bodySmall),
                            if (live == 0)
                              Text(
                                'No words here — players get words from the other groups instead.',
                                style: theme.textTheme.bodySmall?.copyWith(color: Colors.orange.shade800),
                              ),
                          ],
                        ),
                      );
                    }(),
                    for (final r in rows.where((r) => WordLength.of(r['word'] as String) == group))
                      ListTile(
                        onTap: () => _edit(r),
                        title: Text(
                          r['word'] as String,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2,
                            color: r['published'] as bool ? null : theme.disabledColor,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if ((r['meaning'] as String?)?.isNotEmpty ?? false) r['meaning'],
                            if (!(r['published'] as bool)) 'Hidden',
                          ].join(' · '),
                        ),
                        trailing: Switch(
                          value: r['published'] as bool,
                          onChanged: (v) => _setPublished(r, v),
                        ),
                      ),
                  ],
                ],
              ),
            ),
    );
  }
}

/// Add ([row] null) or edit a word. Pops with true when something changed.
class _WordDialog extends StatefulWidget {
  const _WordDialog({this.row});

  final Map<String, dynamic>? row;

  @override
  State<_WordDialog> createState() => _WordDialogState();
}

class _WordDialogState extends State<_WordDialog> {
  late final _word = TextEditingController(text: widget.row?['word'] as String?);
  late final _meaning = TextEditingController(text: widget.row?['meaning'] as String?);
  late bool _published = widget.row?['published'] as bool? ?? true;

  /// Published letter photos, the same ones players see.
  final _letters = SignRepository.instance.all().then(
    (signs) => {
      for (final s in signs)
        if (s.mode == SignMode.alphabet && s.label.length == 1) s.label.toUpperCase(): s,
    },
  );
  bool _busy = false;
  String? _error;

  bool get _isNew => widget.row == null;

  SupabaseClient get _db => Supabase.instance.client;

  @override
  void dispose() {
    _word.dispose();
    _meaning.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      setState(() => _error = e.code == '23505' ? 'This word is already in the list.' : e.message);
    } catch (e) {
      setState(() => _error = 'Could not save: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  void _save() {
    final word = SpeedRunWords.normalize(_word.text);
    final problem = SpeedRunWords.validate(word);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final meaning = _meaning.text.trim();
    final data = {'word': word, 'meaning': meaning.isEmpty ? null : meaning, 'published': _published};
    _run(() async {
      if (_isNew) {
        await _db.from('speed_run_words').insert(data);
      } else {
        await _db.from('speed_run_words').update(data).eq('id', widget.row!['id']);
      }
    });
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${widget.row!['word']}?'),
        content: const Text('It will be removed from the Speed Run. To hide it for now, turn it off instead.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (sure != true) return;
    _run(() => _db.from('speed_run_words').delete().eq('id', widget.row!['id']));
  }

  @override
  Widget build(BuildContext context) {
    final word = SpeedRunWords.normalize(_word.text);
    return AlertDialog(
      title: Text(_isNew ? 'Add word' : 'Edit word'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _word,
              autofocus: _isNew,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Word', hintText: 'e.g. MAKAN', border: OutlineInputBorder()),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (word.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${word.length} letters · ${WordLength.of(word).title} group',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 8),
              FutureBuilder<Map<String, Sign>>(
                future: _letters,
                builder: (context, snap) => snap.hasData
                    ? _LetterPreview(word: word, letters: snap.data!)
                    : const LinearProgressIndicator(),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _meaning,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Meaning (optional)',
                hintText: 'e.g. Eat',
                border: OutlineInputBorder(),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show in game'),
              value: _published,
              onChanged: (v) => setState(() => _published = v),
            ),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
      actions: [
        if (!_isNew)
          TextButton(
            onPressed: _busy ? null : _delete,
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Delete'),
          ),
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Save')),
      ],
    );
  }
}

/// The word as the letter photos players will see, so an admin can check it
/// before saving. Letters without a published photo are flagged.
class _LetterPreview extends StatelessWidget {
  const _LetterPreview({required this.word, required this.letters});

  final String word;
  final Map<String, Sign> letters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final missing = {for (final c in word.split('')) if (!letters.containsKey(c)) c};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final c in word.split(''))
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                      border: missing.contains(c) ? Border.all(color: theme.colorScheme.error, width: 2) : null,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: letters[c] == null
                        ? Icon(Icons.question_mark_rounded, size: 18, color: theme.colorScheme.error)
                        : SignImage(letters[c]!, fit: BoxFit.cover, decodeWidth: 36),
                  ),
                  Text(c, style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
          ],
        ),
        if (missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'No published photo for ${missing.join(', ')} — players won\'t get this word until '
              '${missing.length == 1 ? 'that letter has' : 'those letters have'} one (Manage signs).',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
            ),
          ),
      ],
    );
  }
}
