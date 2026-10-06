import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sfx.dart';
import '../services/sign_motion.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../theme/learn_style.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import '../widgets/sign_motion_view.dart';
import '../widgets/xp_chip.dart';

/// Board sizes: pairs and columns.
enum MemoryLevel {
  easy('Easy', 6, 3),
  medium('Medium', 8, 4),
  hard('Hard', 10, 4);

  const MemoryLevel(this.title, this.pairs, this.columns);

  final String title;
  final int pairs;
  final int columns;
}

/// Flip cards to pair each sign picture with its letter, number or word.
/// No camera, so it works anywhere. Fewer moves = more stars and XP.
class MemoryMatchScreen extends StatefulWidget {
  const MemoryMatchScreen({super.key});

  /// Id for best scores, e.g. "word:8".
  static String boardId(SignMode mode, MemoryLevel level) => '${mode.name}:${level.pairs}';

  @override
  State<MemoryMatchScreen> createState() => _MemoryMatchScreenState();
}

enum _Phase { setup, dealing, playing, done }

class _Card {
  _Card(this.sign, {required this.picture});

  final Sign sign;

  /// The picture half of the pair; the other half shows the text.
  final bool picture;
  bool faceUp = false;
  bool matched = false;
}

class _MemoryMatchScreenState extends State<MemoryMatchScreen> {
  final _random = Random();
  final _bimo = MascotController();

  List<Sign> _signs = const [];
  bool _loading = true;

  SignMode _mode = SignMode.alphabet;
  MemoryLevel _level = MemoryLevel.easy;

  _Phase _phase = _Phase.setup;
  List<_Card> _cards = [];
  int? _first; // index of the card waiting for its pair
  bool _checking = false; // two unmatched cards are showing
  int _moves = 0;
  int _found = 0;
  MascotMood _mood = MascotMood.idle;
  final _clock = Stopwatch();
  Timer? _tick;
  bool _newBest = false;

  @override
  void initState() {
    super.initState();
    SignRepository.instance.all().then((signs) {
      if (mounted) {
        setState(() {
          _signs = signs;
          _loading = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// Signs that can be a card: letters and numbers all have photos; words
  /// need a photo or a motion recording.
  Future<List<Sign>> _pool(SignMode mode) async {
    final signs = _signs.where((s) => s.mode == mode).toList()..shuffle(_random);
    if (mode != SignMode.word) return signs.where((s) => s.hasImage).toList();
    final usable = <Sign>[];
    for (final s in signs) {
      if (s.hasImage || await SignMotion.load(s.label) != null) usable.add(s);
      if (usable.length == _level.pairs) break;
    }
    return usable;
  }

  int _available(SignMode mode) {
    final count = _signs.where((s) => s.mode == mode).length;
    return mode == SignMode.word ? count : _signs.where((s) => s.mode == mode && s.hasImage).length;
  }

  // ---- Game flow -------------------------------------------------------------

  Future<void> _start() async {
    final picked = (await _pool(_mode)).take(_level.pairs).toList();
    if (!mounted || picked.length < _level.pairs) return;
    for (final s in picked.where((s) => s.hasImage)) {
      precacheImage(s.imageProvider, context);
    }
    _tick?.cancel();
    _clock
      ..stop()
      ..reset();
    setState(() {
      _cards = [
        for (final s in picked) ...[_Card(s, picture: true), _Card(s, picture: false)],
      ]..shuffle(_random);
      _first = null;
      _checking = false;
      _moves = 0;
      _found = 0;
      _mood = MascotMood.idle;
      _newBest = false;
      _phase = _Phase.dealing;
    });
    // Let the cards fly in before the clock starts.
    await Future<void>.delayed(Duration(milliseconds: 400 + 40 * _cards.length));
    if (!mounted || _phase != _Phase.dealing) return;
    setState(() => _phase = _Phase.playing);
    _clock.start();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  void _tap(int i) {
    final card = _cards[i];
    if (_phase != _Phase.playing || _checking || card.faceUp || card.matched) return;
    HapticFeedback.selectionClick();
    setState(() => card.faceUp = true);
    final first = _first;
    if (first == null) {
      _first = i;
      return;
    }
    _first = null;
    _moves++;
    final other = _cards[first];
    if (other.sign.key == card.sign.key) {
      setState(() {
        card.matched = other.matched = true;
        _found++;
        _mood = MascotMood.happy;
      });
      Sfx.play(Sound.correct);
      Speech.instance.speak(card.sign.spoken);
      _bimo.celebrate();
      if (_found == _level.pairs) Timer(const Duration(milliseconds: 900), _finish);
    } else {
      setState(() {
        _checking = true;
        _mood = MascotMood.idle;
      });
      Timer(const Duration(milliseconds: 950), () {
        if (!mounted) return;
        setState(() {
          card.faceUp = other.faceUp = false;
          _checking = false;
        });
      });
    }
  }

  void _finish() {
    if (!mounted) return;
    _clock.stop();
    _tick?.cancel();
    final best = UserData.instance.recordMemory(
      MemoryMatchScreen.boardId(_mode, _level),
      pairs: _level.pairs,
      moves: _moves,
    );
    Sfx.play(Sound.complete);
    setState(() {
      _newBest = best;
      _phase = _Phase.done;
    });
  }

  int get _stars => UserData.memoryStars(pairs: _level.pairs, moves: _moves);

  static String _time(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  // ---- UI --------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🧠 Memory Match'),
        actions: [
          if (_phase == _Phase.playing || _phase == _Phase.dealing)
            IconButton(tooltip: 'New board', icon: const Icon(Icons.refresh_rounded), onPressed: _start),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : switch (_phase) {
                _Phase.setup => _setup(context),
                _Phase.done => _results(context),
                _ => _board(context),
              },
      ),
    );
  }

  Widget _setup(BuildContext context) {
    final theme = Theme.of(context);
    final data = UserData.instance;
    final enough = _available(_mode) >= _level.pairs;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Center(child: Mascot(size: 130, mood: MascotMood.happy, celebrateOnStart: true)),
        const SizedBox(height: 8),
        Text(
          'Find the matching pairs!',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        for (final (emoji, text) in [
          ('🃏', 'Flip two cards at a time'),
          ('🔗', 'Match each sign picture with its meaning'),
          ('⭐', 'Fewer moves = more stars and XP'),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 12),
                Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
              ],
            ),
          ),
        const SizedBox(height: 20),
        Text('Signs', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        SegmentedButton<SignMode>(
          segments: const [
            ButtonSegment(value: SignMode.alphabet, label: Text('ABC'), icon: Text('🔤')),
            ButtonSegment(value: SignMode.number, label: Text('123'), icon: Text('🔢')),
            ButtonSegment(value: SignMode.word, label: Text('Words'), icon: Text('💬')),
          ],
          selected: {_mode},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _mode = v.first),
        ),
        const SizedBox(height: 20),
        Text('Level', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final level in MemoryLevel.values)
          _LevelTile(
            level: level,
            selected: level == _level,
            bestStars: data.memoryBestStars(MemoryMatchScreen.boardId(_mode, level)),
            onTap: () => setState(() => _level = level),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start', style: TextStyle(fontSize: 16)),
          onPressed: enough ? _start : null,
        ),
        if (!enough)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Not enough signs for this level yet — pick an easier one.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  Widget _board(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Mascot(size: 54, mood: _mood, controller: _bimo),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _Pill('🔗 $_found/${_level.pairs}'),
                    _Pill('👆 $_moves moves'),
                    _Pill('⏱ ${_time(_clock.elapsed)}'),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: LayoutBuilder(
              builder: (context, box) {
                const gap = 8.0;
                final cols = _level.columns;
                final rows = (_cards.length / cols).ceil();
                var w = (box.maxWidth - gap * (cols - 1)) / cols;
                var h = (box.maxHeight - gap * (rows - 1)) / rows;
                // Keep cards card-shaped: between 3:5 and 9:10.
                if (w / h > 0.9) w = h * 0.9;
                if (w / h < 0.6) h = w / 0.6;
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var r = 0; r < rows; r++)
                        Padding(
                          padding: EdgeInsets.only(top: r == 0 ? 0 : gap),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var c = 0; c < cols && r * cols + c < _cards.length; c++)
                                Padding(
                                  padding: EdgeInsets.only(left: c == 0 ? 0 : gap),
                                  child: _dealt(
                                    r * cols + c,
                                    SizedBox(
                                      width: w,
                                      height: h,
                                      child: _FlipCard(
                                        card: _cards[r * cols + c],
                                        onTap: () => _tap(r * cols + c),
                                        theme: theme,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// Cards pop onto the table one after another when a board starts.
  Widget _dealt(int i, Widget child) {
    return TweenAnimationBuilder<double>(
      key: ObjectKey(_cards[i]),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 300 + 40 * i),
      curve: Interval(40 * i / (300 + 40 * i), 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
      ),
      child: child,
    );
  }

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final stars = _stars;
    final pairs = [
      for (final c in _cards)
        if (c.picture) c.sign,
    ];
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(child: Mascot(size: 130, mood: MascotMood.happy, celebrateOnStart: true)),
        const SizedBox(height: 8),
        Text(
          stars == 3
              ? 'Hebat! Super memory! 🎉'
              : stars == 2
              ? 'Bagus! Nicely done!'
              : 'All pairs found — keep practising!',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 500 + 250 * i),
                curve: Interval(0.4 + 0.15 * i, 1, curve: Curves.elasticOut),
                builder: (context, t, child) => Transform.scale(scale: t, child: child),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    Icons.star_rounded,
                    size: i == 1 ? 60 : 48,
                    color: i < stars ? const Color(0xFFFACC15) : theme.colorScheme.outlineVariant,
                  ),
                ),
              ),
          ],
        ),
        XpChip(UserData.memoryXp(pairs: _level.pairs, stars: stars)),
        if (_newBest)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Center(
              child: Chip(
                avatar: Icon(Icons.emoji_events, color: Colors.amber),
                label: Text('New best!'),
              ),
            ),
          ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _Stat(label: 'Moves', value: '$_moves'),
                _Stat(label: 'Time', value: _time(_clock.elapsed)),
                _Stat(label: 'Level', value: _level.title),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Signs you matched', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in pairs)
              ActionChip(
                avatar: s.hasImage
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SignImage(s, width: 24, height: 24, fit: BoxFit.cover, decodeWidth: 24),
                      )
                    : null,
                label: Text(s.mode == SignMode.word ? s.malay : s.label),
                onPressed: () => Speech.instance.speak(s.spoken),
              ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.replay_rounded),
          label: const Text('Play again', style: TextStyle(fontSize: 16)),
          onPressed: _start,
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () => setState(() => _phase = _Phase.setup),
          child: const Text('Change level'),
        ),
      ],
    );
  }
}

/// A card that turns over in 3D. The back is the same for every card; the
/// front is the sign picture or its meaning. Matched cards get a green glow.
class _FlipCard extends StatelessWidget {
  const _FlipCard({required this.card, required this.onTap, required this.theme});

  final _Card card;
  final VoidCallback onTap;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: card.faceUp ? 1 : 0),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOut,
        builder: (context, t, _) {
          final showFront = t >= 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015) // perspective
              ..rotateY(pi * t),
            child: showFront
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationY(pi), // un-mirror the front
                    child: _front(),
                  )
                : _back(),
          );
        },
      ),
    );
  }

  Widget _back() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF14B8A6), Color(0xFF0EA5E9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.5,
          child: FittedBox(child: Icon(Icons.back_hand_rounded, color: Colors.white.withValues(alpha: 0.55))),
        ),
      ),
    );
  }

  Widget _front() {
    final sign = card.sign;
    final color = LearnStyle.topic(sign.topicTitle).color;
    final Widget content;
    if (card.picture) {
      content = sign.hasImage || sign.mode != SignMode.word
          // Photos are wider than the card; fill it (the hand is in the middle).
          ? SignImage(sign, fit: BoxFit.cover, decodeWidth: 200)
          : FutureBuilder<SignMotion?>(
              future: SignMotion.load(sign.label),
              builder: (context, snap) => snap.data == null
                  ? const SizedBox.expand()
                  // Plays while it's one of the two cards being compared.
                  : SignMotionView(motion: snap.data!, color: color, animate: !card.matched),
            );
    } else {
      final word = sign.mode == SignMode.word;
      content = Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: FittedBox(
                child: Text(
                  word ? sign.malay : sign.label,
                  style: TextStyle(fontSize: word ? 22 : 44, fontWeight: FontWeight.w900, color: color),
                ),
              ),
            ),
            if (word)
              Flexible(
                child: FittedBox(
                  child: Text(sign.english, style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
                ),
              ),
          ],
        ),
      );
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: card.picture ? Colors.white : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: card.matched ? const Color(0xFF22C55E) : theme.colorScheme.outline,
          width: card.matched ? 3 : 1,
        ),
        boxShadow: card.matched
            ? [BoxShadow(color: const Color(0xFF22C55E).withValues(alpha: 0.45), blurRadius: 12)]
            : const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          content,
          if (card.matched)
            const Positioned(
              right: 4,
              top: 4,
              child: Icon(Icons.check_circle_rounded, color: Color(0xFF22C55E), size: 20),
            ),
        ],
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({required this.level, required this.selected, required this.bestStars, required this.onTap});

  final MemoryLevel level;
  final bool selected;
  final int bestStars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = const Color(0xFF14B8A6);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? accent.withValues(alpha: 0.12) : theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? accent : theme.colorScheme.outline, width: selected ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(level.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      Text('${level.pairs} pairs · ${level.pairs * 2} cards', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                for (var i = 0; i < 3; i++)
                  Icon(
                    Icons.star_rounded,
                    size: 22,
                    color: i < bestStars ? const Color(0xFFFACC15) : theme.colorScheme.outlineVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
