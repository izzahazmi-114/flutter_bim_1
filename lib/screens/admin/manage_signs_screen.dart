import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/sign.dart';
import '../../models/sign_mode.dart';
import '../../widgets/sign_image.dart';
import 'sign_edit_screen.dart';

/// All signs in Supabase, including drafts, grouped by category.
class ManageSignsScreen extends StatefulWidget {
  const ManageSignsScreen({super.key});

  @override
  State<ManageSignsScreen> createState() => _ManageSignsScreenState();
}

class _ManageSignsScreenState extends State<ManageSignsScreen> {
  List<Map<String, dynamic>>? _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await Supabase.instance.client.from('signs').select().order('sort_order', ascending: true);
      final known = {for (final m in SignMode.values) m.name};
      final list = [for (final r in rows) if (known.contains(r['category'])) r];
      list.sort((a, b) =>
          SignMode.values.byName(a['category']).index - SignMode.values.byName(b['category']).index);
      setState(() {
        _rows = list;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = 'Could not load signs: $e');
    }
  }

  Future<void> _open([Map<String, dynamic>? row]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SignEditScreen(row: row)),
    );
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      appBar: AppBar(title: const Text('Manage signs')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Add sign'),
        onPressed: () => _open(),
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
                      for (final mode in SignMode.values) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                          child: Text(mode.title, style: Theme.of(context).textTheme.titleMedium),
                        ),
                        for (final r in rows.where((r) => r['category'] == mode.name)) _SignRow(r, () => _open(r)),
                      ],
                    ],
                  ),
                ),
    );
  }
}

class _SignRow extends StatelessWidget {
  const _SignRow(this.row, this.onTap);

  final Map<String, dynamic> row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sign = Sign.fromRow(row);
    final published = row['published'] as bool;
    return ListTile(
      onTap: onTap,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SignImage(sign, width: 56, height: 42, fit: BoxFit.cover),
      ),
      title: Text('${sign.label} · ${sign.english}'),
      subtitle: Wrap(
        spacing: 6,
        children: [
          if (!published) const _Tag('Draft', Colors.orange),
          if (!sign.recognizable) const _Tag('Not in camera model', Colors.blueGrey),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: color)),
    );
  }
}
