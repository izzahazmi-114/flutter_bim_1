import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../theme/learn_style.dart';
import '../widgets/sign_card.dart';

/// What the filter bar is set to: everything, favourites, or one category.
enum _Filter { all, favorites, alphabet, number, word }

extension on _Filter {
  SignMode? get mode => switch (this) {
    _Filter.alphabet => SignMode.alphabet,
    _Filter.number => SignMode.number,
    _Filter.word => SignMode.word,
    _ => null,
  };
}

class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key});

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final _signs = SignRepository.instance.all();
  final _search = TextEditingController();
  _Filter _filter = _Filter.all;
  String? _topic;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Sign s) {
    final mode = _filter.mode;
    if (mode != null && s.mode != mode) return false;
    if (_filter == _Filter.favorites && !UserData.instance.isFavorite(s)) return false;
    if (_topic != null && s.topicTitle != _topic) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return s.label.toLowerCase().contains(q) ||
        s.malay.toLowerCase().contains(q) ||
        s.english.toLowerCase().contains(q);
  }

  void _setFilter(_Filter f) => setState(() {
    _filter = f;
    _topic = null;
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<Sign>>(
          future: _signs,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('Could not load dictionary: ${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final all = snap.data!;
            return ListenableBuilder(
              listenable: UserData.instance,
              builder: (context, _) {
                final shown = all.where(_matches).toList();
                final topics = _filter == _Filter.word
                    ? ({for (final s in all.where((s) => s.mode == SignMode.word)) s.topicTitle}.toList()..sort())
                    : const <String>[];
                // Sections per category when browsing everything; one grid otherwise.
                final sectioned = _filter == _Filter.all && _query.trim().isEmpty;
                return CustomScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverToBoxAdapter(
                      child: _Hero(
                        total: all.length,
                        learned: UserData.instance.learnedCount(all),
                        favorites: all.where(UserData.instance.isFavorite).length,
                        search: _search,
                        onSearch: (v) => setState(() => _query = v),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _FilterBar(
                        filter: _filter,
                        counts: {
                          _Filter.all: all.length,
                          _Filter.favorites: all.where(UserData.instance.isFavorite).length,
                          for (final m in SignMode.values)
                            _Filter.values.byName(m.name): all.where((s) => s.mode == m).length,
                        },
                        onFilter: _setFilter,
                        topics: topics.length > 1 ? topics : const [],
                        topic: _topic,
                        onTopic: (t) => setState(() => _topic = t),
                        background: Theme.of(context).scaffoldBackgroundColor,
                      ),
                    ),
                    if (shown.isEmpty)
                      SliverFillRemaining(hasScrollBody: false, child: _Empty(favorites: _filter == _Filter.favorites))
                    else if (sectioned)
                      for (final m in SignMode.values) ..._section(m, shown.where((s) => s.mode == m).toList())
                    else
                      _grid(shown, showCategory: _filter.mode == null),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  List<Widget> _section(SignMode mode, List<Sign> signs) {
    if (signs.isEmpty) return const [];
    final style = LearnStyle.of(mode);
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: style.color, borderRadius: BorderRadius.circular(8)),
                child: Icon(style.icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Text(mode.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(width: 6),
              Text(
                '${signs.length}',
                style: TextStyle(color: style.color, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => _setFilter(_Filter.values.byName(mode.name)),
                child: Text('See all', style: TextStyle(color: style.color)),
              ),
            ],
          ),
        ),
      ),
      _grid(signs),
    ];
  }

  Widget _grid(List<Sign> signs, {bool showCategory = false}) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    sliver: SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        childAspectRatio: 0.8,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: signs.length,
      itemBuilder: (context, i) => SignCard(sign: signs[i], showCategory: showCategory),
    ),
  );
}

/// Warm gradient header with stats and the search field.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.total,
    required this.learned,
    required this.favorites,
    required this.search,
    required this.onSearch,
  });

  final int total;
  final int learned;
  final int favorites;
  final TextEditingController search;
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFACC15), Color(0xFFF97316)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppTheme.radius + 6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Kamus BIM 📖',
            style: TextStyle(color: Color(0xFF1C1917), fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            'Explore $total signs — tap any card to learn it',
            style: TextStyle(color: const Color(0xFF1C1917).withValues(alpha: 0.75), fontSize: 13),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Stat(emoji: '✅', text: '$learned learned'),
              const SizedBox(width: 8),
              _Stat(emoji: '⭐', text: '$favorites saved'),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: search,
            onChanged: onSearch,
            textInputAction: TextInputAction.search,
            style: const TextStyle(color: Color(0xFF0F172A)),
            decoration: InputDecoration(
              hintText: 'Search a sign…',
              hintStyle: const TextStyle(color: Color(0xFF78716C)),
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF57534E)),
              suffixIcon: ValueListenableBuilder(
                valueListenable: search,
                builder: (context, v, _) => v.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, color: Color(0xFF57534E)),
                        onPressed: () {
                          search.clear();
                          onSearch('');
                        },
                      ),
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF1C1917), width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.emoji, required this.text});

  final String emoji;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(999)),
    child: Text(
      '$emoji $text',
      style: const TextStyle(color: Color(0xFF1C1917), fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

/// Pinned row of colourful category chips (plus word topics when on Word).
class _FilterBar extends SliverPersistentHeaderDelegate {
  _FilterBar({
    required this.filter,
    required this.counts,
    required this.onFilter,
    required this.topics,
    required this.topic,
    required this.onTopic,
    required this.background,
  });

  final _Filter filter;
  final Map<_Filter, int> counts;
  final ValueChanged<_Filter> onFilter;
  final List<String> topics;
  final String? topic;
  final ValueChanged<String?> onTopic;
  final Color background;

  static const _row = 56.0;
  static const _topicRow = 44.0;

  @override
  double get minExtent => topics.isEmpty ? _row : _row + _topicRow;

  @override
  double get maxExtent => minExtent;

  static (String, Color) _look(_Filter f) => switch (f) {
    _Filter.all => ('🌟 All', const Color(0xFF18181B)),
    _Filter.favorites => ('⭐ Saved', const Color(0xFFEAB308)),
    _Filter.alphabet => ('🔤 Alphabet', LearnStyle.alphabet.color),
    _Filter.number => ('🔢 Number', LearnStyle.number.color),
    _Filter.word => ('💬 Word', LearnStyle.word.color),
  };

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return ColoredBox(
      color: background,
      child: Column(
        children: [
          SizedBox(
            height: _row,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              children: [
                for (final f in _Filter.values)
                  _Pill(
                    label: _look(f).$1,
                    count: counts[f] ?? 0,
                    color: _look(f).$2,
                    selected: filter == f,
                    onTap: () => onFilter(f),
                  ),
              ],
            ),
          ),
          if (topics.isNotEmpty)
            SizedBox(
              height: _topicRow,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                children: [
                  _Pill(
                    label: 'All topics',
                    color: LearnStyle.word.color,
                    selected: topic == null,
                    onTap: () => onTopic(null),
                    small: true,
                  ),
                  for (final t in topics)
                    _Pill(
                      label: '${LearnStyle.topic(t).emoji} $t',
                      color: t == 'Other' ? const Color(0xFF64748B) : LearnStyle.topic(t).color,
                      selected: topic == t,
                      onTap: () => onTopic(t),
                      small: true,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  // Tiny row of chips; rebuilding it with the screen is cheap.
  bool shouldRebuild(_FilterBar old) => true;
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
    this.count,
    this.small = false,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? color : color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: small ? 12 : 14),
            child: Row(
              children: [
                Text(
                  label,
                  style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: small ? 12 : 14),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    style: TextStyle(
                      color: selected ? Colors.white.withValues(alpha: 0.85) : color,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.favorites});

  final bool favorites;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(favorites ? '⭐' : '🔍', style: const TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          Text(
            favorites ? 'No saved signs yet' : 'No signs found',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            favorites ? 'Tap the star on any sign to save it here' : 'Try another word, letter or number',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
