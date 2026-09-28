import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sign_repository.dart';
import 'sign_detail_screen.dart';

class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key});

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final _signs = SignRepository.instance.all();
  SignMode? _filter;
  String _query = '';

  bool _matches(Sign s) {
    if (_filter != null && s.mode != _filter) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return s.label.toLowerCase().contains(q) ||
        s.malay.toLowerCase().contains(q) ||
        s.english.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MSL Dictionary')),
      body: FutureBuilder<List<Sign>>(
        future: _signs,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Could not load dictionary: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final signs = snap.data!.where(_matches).toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: SearchBar(
                  hintText: 'Search (e.g. makan, eat, A, 5)',
                  leading: const Icon(Icons.search),
                  elevation: const WidgetStatePropertyAll(0),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    for (final m in <SignMode?>[null, ...SignMode.values])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(m?.title ?? 'All'),
                          selected: _filter == m,
                          onSelected: (_) => setState(() => _filter = m),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: signs.isEmpty
                    ? const Center(child: Text('No signs found'))
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 180,
                          childAspectRatio: 0.8,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: signs.length,
                        itemBuilder: (context, i) => _SignCard(sign: signs[i]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SignCard extends StatelessWidget {
  const _SignCard({required this.sign});

  final Sign sign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SignDetailScreen(sign: sign))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Hero(tag: 'sign-${sign.mode.name}-${sign.label}', child: Image.asset(sign.image, fit: BoxFit.cover)),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sign.label, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  Text(sign.english, style: theme.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
