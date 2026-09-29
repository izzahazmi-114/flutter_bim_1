import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import 'sign_detail_screen.dart';
import '../widgets/sign_image.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('All recognised signs will be removed from this device.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok == true) UserData.instance.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final data = UserData.instance;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recognition history'),
        actions: [
          ListenableBuilder(
            listenable: data,
            builder: (context, _) => IconButton(
              tooltip: 'Clear history',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: data.history.isEmpty ? null : () => _confirmClear(context),
            ),
          ),
        ],
      ),
      body: FutureBuilder<List<Sign>>(
        future: SignRepository.instance.all(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final byKey = {for (final s in snap.data!) s.key: s};
          return ListenableBuilder(
            listenable: data,
            builder: (context, _) {
              final entries = data.history.where((e) => byKey.containsKey(e.signKey)).toList();
              if (entries.isEmpty) {
                return const _Empty(icon: Icons.history, text: 'Signs you recognise will appear here.');
              }
              return ListView.builder(
                itemCount: entries.length,
                itemBuilder: (context, i) {
                  final e = entries[i];
                  final sign = byKey[e.signKey]!;
                  final showDay = i == 0 || !_sameDay(entries[i - 1].time, e.time);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showDay)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                          child: Text(_dayLabel(e.time), style: Theme.of(context).textTheme.labelLarge),
                        ),
                      Dismissible(
                        key: ValueKey('${e.signKey}-${e.time.millisecondsSinceEpoch}'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        onDismissed: (_) => data.removeHistory(e),
                        child: ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SignImage(sign, width: 56, height: 42, fit: BoxFit.cover),
                          ),
                          title: Text(sign.label),
                          subtitle: Text('${sign.english} · ${(e.confidence * 100).round()}% sure'),
                          trailing: Text(_time(e.time)),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => SignDetailScreen(sign: sign)),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static String _dayLabel(DateTime t) {
    final now = DateTime.now();
    if (_sameDay(t, now)) return 'Today';
    if (_sameDay(t, now.subtract(const Duration(days: 1)))) return 'Yesterday';
    return '${t.day}/${t.month}/${t.year}';
  }

  static String _time(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).hintColor;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: color),
          const SizedBox(height: 8),
          Text(text, style: TextStyle(color: color)),
        ],
      ),
    );
  }
}
