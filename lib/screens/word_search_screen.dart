import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../services/word_search_game.dart';
import '../widgets/confetti.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

const _indigo = Color(0xFF6366F1);
const _violet = Color(0xFF8B5CF6);
const _right = Color(0xFF22C55E);

/// One highlight colour per hidden word.
const _wordColors = [Color(0xFFF59E0B), Color(0xFF22C55E), Color(0xFF0EA5E9), Color(0xFFEC4899), Color(0xFFA855F7)];

/// Malay words hidden in a letter grid; each clue is the word's sign. Drag
/// from the first letter to the last (or tap both) to find it. No camera.
class WordSearchScreen extends StatefulWidget {
  const WordSearchScreen({super.key, this.random});

  /// For tests: the same puzzle every time.
  final Random? random;

  @override
  State<WordSearchScreen> createState() => _WordSearchScreenState();
}

enum _Phase { loading, intro, playing, over }

class _WordSearchScreenState extends State<WordSearchScreen> {
  late final _random = widget.random ?? Random();

  List<Sign> _signs = [];
  _Phase _phase = _Phase.loading;
  WordSearchGame? _game;
  bool _newBest = false;

  /// The clue shown big (index into placements).
  int _clue = 0;

  // Timer.
  final _clock = Stopwatch();
  Timer? _tick;

  // Current selection: dragged or tapped from [_anchor] to [_end].
  Cell? _anchor;
  Cell? _end;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final signs = await SignRepository.instance.all();
    if (!mounted) return;
    setState(() {
      _signs = signs;
      _phase = _Phase.intro;
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _game?.dispose();
    super.dispose();
  }

  int get _seconds => _clock.elapsed.inSeconds;

  void _start() {
    final game = WordSearchGame.generate(_signs, _random);
    if (game.placements.isEmpty) return;
    _game?.dispose();
    _clock
      ..reset()
      ..start();
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    setState(() {
      _game = game;
      _clue = 0;
      _anchor = _end = null;
      _newBest = false;
      _phase = _Phase.playing;
    });
  }

  void _select(Cell a, Cell b) {
    final game = _game!;
    final found = game.select(a, b);
    if (found != null) {
      Sfx.play(Sound.correct);
      if (game.done) return _finish();
      // Show the next clue still to find.
      final next = game.placements.indexWhere((p) => !game.found.contains(p.word));
      setState(() => _clue = next);
    } else if (a != b) {
      Sfx.play(Sound.wrong);
    }
  }

  void _finish({bool gaveUp = false}) {
    final game = _game!;
    _clock.stop();
    _tick?.cancel();
    final best = UserData.instance.recordWordSearch(
      score: game.score(seconds: _seconds),
      found: game.found.length,
      finished: !gaveUp,
    );
    Sfx.play(gaveUp ? Sound.wrong : Sound.complete);
    setState(() {
      _newBest = best;
      _phase = _Phase.over;
    });
  }

  // ---- Grid gestures -------------------------------------------------------------

  Cell _cellAt(Offset p, double cellSize) => (
    row: (p.dy ~/ cellSize).clamp(0, WordSearchGame.size - 1),
    col: (p.dx ~/ cellSize).clamp(0, WordSearchGame.size - 1),
  );

  void _onTap(Cell cell) {
    final anchor = _anchor;
    if (anchor == null || anchor == cell) {
      // First tap (or the same letter again: cancel).
      setState(() => _anchor = _end = anchor == cell ? null : cell);
      return;
    }
    setState(() => _anchor = _end = null);
    _select(anchor, cell);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🔍 Word Search'),
        actions: [
          if (_phase == _Phase.playing)
            TextButton(onPressed: () => _finish(gaveUp: true), child: const Text('Give up')),
        ],
      ),
      body: SafeArea(
        child: switch (_phase) {
          _Phase.loading => const Center(child: CircularProgressIndicator()),
          _Phase.intro => _intro(context),
          _Phase.playing => ListenableBuilder(listenable: _game!, builder: (context, _) => _play(context)),
          _Phase.over => _results(context),
        },
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final theme = Theme.of(context);
    final best = UserData.instance.wordSearchBestScore;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [_indigo, _violet]),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            children: [
              const Mascot(size: 90, mood: MascotMood.happy),
              const SizedBox(height: 10),
              // A tiny grid with MAKAN highlighted.
              for (final row in const ['QMAKANT', 'BRTXEUL'])
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < row.length; i++)
                      Container(
                        width: 30,
                        height: 30,
                        margin: const EdgeInsets.all(1.5),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: row.startsWith('Q') && i >= 1 && i <= 5 ? const Color(0xFFFACC15) : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          row[i],
                          style: const TextStyle(fontWeight: FontWeight.w900, color: _indigo),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final (emoji, text) in [
          ('🎬', 'Each clue is a sign: watch it and work out the word'),
          ('🔍', 'Find the Malay word hidden in the letters'),
          ('👆', 'Drag from the first letter to the last — or tap both'),
          ('💡', 'Stuck? A hint shows the meaning (−${WordSearchGame.hintCost} points)'),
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
        if (best > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              '🏆 Best score: $best',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        const SizedBox(height: 16),
        GlowButton(
          colors: const [_indigo, _violet],
          label: 'Start',
          icon: Icons.play_arrow_rounded,
          onPressed: _signs.isEmpty ? null : _start,
        ),
      ],
    );
  }

  Widget _play(BuildContext context) {
    final theme = Theme.of(context);
    final game = _game!;
    final clue = game.placements[_clue];
    final clueFound = game.found.contains(clue.word);
    final seconds = _seconds;
    // Not scrollable: a scrolling page would take vertical drags away from the grid.
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Found ${game.found.length} / ${game.placements.length}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              Text(
                '⏱ ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 14),
              Text(
                '⭐ ${game.score(seconds: seconds)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // The clue: its sign playing big, and what's known about it.
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_indigo, _violet]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SignImage(clue.sign, key: ValueKey(_clue), width: 120, height: 120, fit: BoxFit.cover),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Clue ${_clue + 1}',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      if (clueFound) ...[
                        Text(
                          clue.word,
                          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                        ),
                        Text('✓ ${clue.sign.english}', style: const TextStyle(color: Colors.white)),
                      ] else if (game.hinted.contains(clue.word)) ...[
                        Text(
                          '💡 "${clue.sign.english}"',
                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '${clue.word.length} letters',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                        ),
                      ] else ...[
                        Text(
                          'Which word is this sign? ${clue.word.length} letters',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white70),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.lightbulb_outline, size: 18),
                          label: Text('Hint −${WordSearchGame.hintCost}'),
                          onPressed: () => game.hint(clue),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Clue picker.
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < game.placements.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(game.found.contains(game.placements[i].word) ? '✓' : '${i + 1}'),
                    selected: i == _clue,
                    selectedColor: _violet.withValues(alpha: 0.25),
                    backgroundColor: game.found.contains(game.placements[i].word)
                        ? _wordColors[i % _wordColors.length].withValues(alpha: 0.3)
                        : null,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _clue = i),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // As big a square as fits in the space left.
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final side = min(box.maxWidth, box.maxHeight);
                final cellSize = side / WordSearchGame.size;
                final selection = _anchor == null ? null : WordSearchGame.line(_anchor!, _end ?? _anchor!);
                return Center(
                  child: SizedBox.square(
                    dimension: side,
                    child: GestureDetector(
                      key: const ValueKey('word-search-grid'),
                      onPanStart: (d) => setState(() => _anchor = _end = _cellAt(d.localPosition, cellSize)),
                      onPanUpdate: (d) => setState(() => _end = _cellAt(d.localPosition, cellSize)),
                      onPanEnd: (_) {
                        final (a, b) = (_anchor, _end);
                        setState(() => _anchor = _end = null);
                        if (a != null && b != null && a != b) _select(a, b);
                      },
                      onTapUp: (d) => _onTap(_cellAt(d.localPosition, cellSize)),
                      child: CustomPaint(
                        painter: _GridPainter(
                          game: game,
                          selection: selection,
                          cellSize: cellSize,
                          letterColor: theme.colorScheme.onSurface,
                          lineColor: theme.colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _results(BuildContext context) {
    final game = _game!;
    final seconds = _seconds;
    final all = game.done;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_indigo, _violet],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  Mascot(size: 110, mood: all ? MascotMood.happy : MascotMood.sad, celebrateOnStart: all),
                  const SizedBox(height: 6),
                  Text(
                    all ? 'Hebat! All words found 🎉' : 'Here are the words you missed',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    '${game.score(seconds: seconds)}',
                    style: const TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    'points · ${game.found.length} of ${game.placements.length} words'
                    ' · ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
                  ),
                ],
              ),
            ),
            XpChip(UserData.wordSearchXp(game.found.length, finished: all)),
            if (_newBest)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Center(
                  child: Chip(
                    avatar: Icon(Icons.emoji_events, color: Colors.amber),
                    label: Text('New best score!'),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            for (final p in game.placements)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SignImage(p.sign, width: 48, height: 48, fit: BoxFit.cover, decodeWidth: 48),
                ),
                title: Text(p.word, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
                subtitle: Text(p.sign.english),
                trailing: Icon(
                  game.found.contains(p.word) ? Icons.check_circle : Icons.cancel,
                  color: game.found.contains(p.word) ? _right : Theme.of(context).colorScheme.error,
                ),
              ),
            const SizedBox(height: 12),
            GlowButton(
              colors: const [_indigo, _violet],
              label: 'New puzzle',
              icon: Icons.replay_rounded,
              onPressed: _start,
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => setState(() => _phase = _Phase.intro),
              child: const Text('Back'),
            ),
          ],
        ),
        if (all) const Positioned.fill(child: IgnorePointer(child: Confetti(pieces: 50))),
      ],
    );
  }
}

/// Letters, capsules over found words, and the current selection.
class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.game,
    required this.selection,
    required this.cellSize,
    required this.letterColor,
    required this.lineColor,
  });

  final WordSearchGame game;
  final List<Cell>? selection;
  final double cellSize;
  final Color letterColor;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final n = WordSearchGame.size;
    // Faint grid lines.
    final grid = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    for (var i = 1; i < n; i++) {
      canvas.drawLine(Offset(i * cellSize, 0), Offset(i * cellSize, size.height), grid);
      canvas.drawLine(Offset(0, i * cellSize), Offset(size.width, i * cellSize), grid);
    }
    for (var i = 0; i < game.placements.length; i++) {
      final p = game.placements[i];
      if (game.found.contains(p.word)) {
        _capsule(canvas, p.cells, _wordColors[i % _wordColors.length].withValues(alpha: 0.45));
      }
    }
    if (selection != null) _capsule(canvas, selection!, _violet.withValues(alpha: 0.35));

    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final tp = TextPainter(
          text: TextSpan(
            text: game.grid[r][c],
            style: TextStyle(color: letterColor, fontSize: cellSize * 0.5, fontWeight: FontWeight.w800),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(c * cellSize + (cellSize - tp.width) / 2, r * cellSize + (cellSize - tp.height) / 2));
      }
    }
  }

  /// A rounded band from the first cell to the last.
  void _capsule(Canvas canvas, List<Cell> cells, Color color) {
    Offset centre(Cell c) => Offset((c.col + 0.5) * cellSize, (c.row + 0.5) * cellSize);
    canvas.drawLine(
      centre(cells.first),
      centre(cells.last),
      Paint()
        ..color = color
        ..strokeWidth = cellSize * 0.8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_GridPainter old) => true;
}
