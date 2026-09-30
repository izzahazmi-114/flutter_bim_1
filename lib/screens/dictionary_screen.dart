import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sign_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import '../widgets/sign_card.dart';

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
    final colors = FeatureColors.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<Sign>>(
        future: _signs,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Could not load dictionary: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final signs = snap.data!.where(_matches).toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: FeatureHeader(
                  title: 'Dictionary',
                  subtitle: '${snap.data!.length} BIM signs to discover',
                  icon: Icons.menu_book_rounded,
                  color: colors.dictionary,
                  soft: colors.dictionarySoft,
                  onColor: BimColors.navy,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: SearchBar(
                  hintText: 'Search (e.g. makan, eat, A, 5)',
                  leading: const Icon(Icons.search),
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
                          selectedColor: colors.dictionary,
                          labelStyle: _filter == m ? const TextStyle(color: BimColors.navy) : null,
                          checkmarkColor: BimColors.navy,
                          onSelected: (_) => setState(() => _filter = m),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: signs.isEmpty
                    ? const Center(child: Text('No signs found'))
                    : SignGrid(signs: signs),
              ),
            ],
          );
        },
        ),
      ),
    );
  }
}
