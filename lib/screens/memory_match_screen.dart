import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/duel_service.dart';
import '../services/sfx.dart';
import '../services/sign_motion.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../theme/learn_style.dart';
import '../widgets/confetti.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import '../widgets/sign_motion_view.dart';
import '../widgets/xp_chip.dart';
import 'duel_result_screen.dart';

/// Board sizes: pairs and columns.
enum MemoryLevel {
  easy('Easy', 6, 3, '🌱'),
  medium('Medium', 8, 4, '🔥'),
  hard('Hard', 10, 4, '🏆');

  const MemoryLevel(this.title, this.pairs, this.columns, this.emoji);

  final String title;
  final int pairs;
  final int columns;
  final String emoji;

  int get rows => (pairs * 2 / columns).ceil();
}

/// Game colours: teal → sky, like the Memory Match card on the Learn screen.
const _teal = Color(0xFF14B8A6);
const _sky = Color(0xFF0EA5E9);
const _green = Color(0xFF22C55E);
const _gold = Color(0xFFFACC15);
const _gameGradient = LinearGradient(colors: [_teal, _sky], begin: Alignment.topLeft, end: Alignment.bottomRight);

/// Look of each category tile: emoji, label and gradient.
const _categories = {
  SignMode.alphabet: ('🔤', 'ABC', [Color(0xFFF97316), Color(0xFFF43F5E)]),
  SignMode.number: ('🔢', '123', [Color(0xFF3B82F6), Color(0xFF6366F1)]),
  SignMode.word: ('💬', 'Words', [Color(0xFFA855F7), Color(0xFFEC4899)]),
};

/// Flip cards to pair each sign picture with its letter, number or word.
/// No camera, so it works anywhere. Fewer moves = more stars and XP.
class MemoryMatchScreen extends StatefulWidget {
  const MemoryMatchScreen({super.key, this.duel});

  /// Play this Friend Duel's board instead of choosing one; the moves are
  /// sent to the duel at the end.
  final Duel? duel;

  /// Id for best scores, e.g. "word:8".
  static String boardId(SignMode mode, MemoryLevel level) => '${mode.name}:${level.pairs}';

  @override
  State<MemoryMatchScreen> createState() => _MemoryMatchScreenState();
}

enum _Phase { setup, dealing, playing, cleared, done }

class _Card {
  _Card(this.sign, {required this.picture});

  final Sign sign;

  /// The picture half of the pair; the other half shows the text.
  final bool picture;
  bool faceUp = false;
  bool matched = false;

  /// Bumped to make the card shake (a wrong pair).
  int shakes = 0;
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
  int _combo = 0; // matches in a row
  MascotMood _mood = MascotMood.idle;
  final _clock = Stopwatch();
  Timer? _tick;
  bool _newBest = false;

  @override
  void initState() {
    super.initState();
    SignRepository.instance.all().then((signs) {
      if (!mounted) return;
      final duel = widget.duel;
      setState(() {
        _signs = signs;
        _loading = false;
        if (duel != null) {
          _mode = duel.mode;
          _level = MemoryLevel.values.firstWhere(
            (l) => l.pairs * 2 == duel.cards.length,
            orElse: () => MemoryLevel.medium,
          );
        }
      });
      if (duel != null) _start();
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
    final List<_Card> cards;
    final duel = widget.duel;
    if (duel != null) {
      // The duel's board, in its order, so both players get the same one.
      final byKey = {for (final s in _signs) s.key: s};
      cards = [
        for (final c in duel.cards)
          if (byKey[c.sign] != null) _Card(byKey[c.sign]!, picture: c.picture),
      ];
    } else {
      final picked = (await _pool(_mode)).take(_level.pairs).toList();
      if (!mounted || picked.length < _level.pairs) return;
      cards = [
        for (final s in picked) ...[_Card(s, picture: true), _Card(s, picture: false)],
      ]..shuffle(_random);
    }
    if (!mounted) return;
    for (final s in cards.map((c) => c.sign).toSet().where((s) => s.hasImage)) {
      precacheImage(s.imageProvider, context);
    }
    _tick?.cancel();
    _clock
      ..stop()
      ..reset();
    setState(() {
      _cards = cards;
      _first = null;
      _checking = false;
      _moves = 0;
      _found = 0;
      _combo = 0;
      _mood = MascotMood.idle;
      _newBest = false;
      _phase = _Phase.dealing;
    });
    // Let the cards fly in before the clock starts.
    await Future<void>.delayed(Duration(milliseconds: 400 + 45 * _cards.length));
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
      // Looking for its pair.
      setState(() {
        _first = i;
        _mood = MascotMood.thinking;
      });
      return;
    }
    _first = null;
    _moves++;
    final other = _cards[first];
    if (other.sign.key == card.sign.key) {
      setState(() {
        card.matched = other.matched = true;
        _found++;
        _combo++;
        _mood = MascotMood.happy;
      });
      Sfx.play(Sound.correct);
      Speech.instance.speak(card.sign.spoken);
      _bimo.celebrate();
      if (_found == _level.pairs) _cleared();
    } else {
      setState(() {
        _checking = true;
        _combo = 0;
        _mood = MascotMood.oops;
      });
      // Shake once both are face up, then turn them back over.
      Timer(const Duration(milliseconds: 380), () {
        if (!mounted) return;
        HapticFeedback.lightImpact();
        setState(() {
          card.shakes++;
          other.shakes++;
        });
      });
      Timer(const Duration(milliseconds: 1000), () {
        if (!mounted) return;
        setState(() {
          card.faceUp = other.faceUp = false;
          _checking = false;
        });
      });
    }
  }

  /// Confetti on the board, then the results.
  void _cleared() {
    _clock.stop();
    _tick?.cancel();
    Timer(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _phase = _Phase.cleared);
      Sfx.play(Sound.complete);
    });
    Timer(const Duration(milliseconds: 2100), _finish);
  }

  void _finish() {
    if (!mounted) return;
    if (widget.duel != null) {
      _sendDuel();
      return;
    }
    final best = UserData.instance.recordMemory(
      MemoryMatchScreen.boardId(_mode, _level),
      pairs: _level.pairs,
      moves: _moves,
    );
    setState(() {
      _newBest = best;
      _phase = _Phase.done;
    });
  }

  /// Duel mode: save the moves to the duel, then show who won.
  Future<void> _sendDuel({bool gaveUp = false}) async {
    final duel = widget.duel!;
    while (mounted) {
      try {
        await DuelService.submitGame(
          duel.id,
          score: gaveUp ? 999 : _moves,
          timeMs: _clock.elapsedMilliseconds,
          stats: {'pairs': _level.pairs, 'found': _found},
        );
        break;
      } catch (_) {
        if (!mounted) return;
        final retry = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Could not save'),
            content: const Text('Check your internet connection and try again.'),
            actions: [FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Try again'))],
          ),
        );
        if (retry != true) return;
      }
    }
    if (!gaveUp) {
      UserData.instance.recordMemory(MemoryMatchScreen.boardId(_mode, _level), pairs: _level.pairs, moves: _moves);
    }
    UserData.instance.countDuelPlayed();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DuelResultScreen(duelId: duel.id)));
  }

  /// Leaving a duel mid-game counts as giving up.
  Future<void> _leaveDuel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave the duel?'),
        content: const Text('Your friend will win this one.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep playing')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Leave')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _clock.stop();
    _tick?.cancel();
    await _sendDuel(gaveUp: true);
  }

  int get _stars => UserData.memoryStars(pairs: _level.pairs, moves: _moves);

  static String _time(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  // ---- UI --------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final inGame = _phase == _Phase.dealing || _phase == _Phase.playing;
    final duel = widget.duel != null;
    return PopScope(
      canPop: !duel || !inGame,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leaveDuel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(duel ? '⚔️ Memory Duel' : '🧠 Memory Match'),
          actions: [
            if (inGame && !duel)
              IconButton(tooltip: 'New board', icon: const Icon(Icons.refresh_rounded), onPressed: _start),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(a), child: child),
                  ),
                  child: switch (_phase) {
                    _Phase.setup => KeyedSubtree(key: const ValueKey('setup'), child: _setup(context)),
                    _Phase.done => KeyedSubtree(key: const ValueKey('done'), child: _results(context)),
                    _ => KeyedSubtree(key: const ValueKey('board'), child: _board(context)),
                  },
                ),
        ),
      ),
    );
  }

  // ---- Setup -----------------------------------------------------------------

  Widget _setup(BuildContext context) {
    final theme = Theme.of(context);
    final data = UserData.instance;
    final enough = _available(_mode) >= _level.pairs;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const _Hero(),
        const SizedBox(height: 14),
        const Row(
          children: [
            Expanded(
              child: _HowTo(emoji: '🃏', text: 'Flip 2 cards'),
            ),
            SizedBox(width: 8),
            Expanded(
              child: _HowTo(emoji: '🔗', text: 'Sign + meaning'),
            ),
            SizedBox(width: 8),
            Expanded(
              child: _HowTo(emoji: '⭐', text: 'Fewer moves'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text('Choose signs', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (i, mode) in SignMode.values.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: _CategoryTile(
                  mode: mode,
                  count: _available(mode),
                  selected: mode == _mode,
                  onTap: () => setState(() => _mode = mode),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        Text('Choose level', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final level in MemoryLevel.values)
          _LevelTile(
            level: level,
            selected: level == _level,
            bestStars: data.memoryBestStars(MemoryMatchScreen.boardId(_mode, level)),
            onTap: () => setState(() => _level = level),
          ),
        const SizedBox(height: 12),
        GlowButton(
          label: 'Start',
          icon: Icons.play_arrow_rounded,
          colors: const [_teal, _sky],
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

  // ---- Board -----------------------------------------------------------------

  Widget _board(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Row(
                children: [
                  Mascot(size: 58, mood: _mood, controller: _bimo),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _Pill(icon: Icons.touch_app_rounded, text: '$_moves', color: const Color(0xFF8B5CF6)),
                            const SizedBox(width: 6),
                            _Pill(icon: Icons.timer_rounded, text: _time(_clock.elapsed), color: _sky),
                            const Spacer(),
                            _ComboBadge(combo: _combo),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _ProgressBar(found: _found, pairs: _level.pairs),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(10, 2, 10, 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  // The "table" the cards lie on.
                  gradient: LinearGradient(
                    colors: [
                      _teal.withValues(alpha: dark ? 0.18 : 0.10),
                      _sky.withValues(alpha: dark ? 0.18 : 0.12),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: _teal.withValues(alpha: 0.25)),
                ),
                child: LayoutBuilder(builder: (context, box) => _grid(box)),
              ),
            ),
          ],
        ),
        if (_phase == _Phase.cleared) ...[
          const Positioned.fill(child: Confetti()),
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (context, t, child) => Transform.scale(scale: t, child: child),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                decoration: BoxDecoration(
                  gradient: _gameGradient,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [BoxShadow(color: _teal.withValues(alpha: 0.5), blurRadius: 24)],
                ),
                child: const Text(
                  'All pairs found! 🎉',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _grid(BoxConstraints box) {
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
                      child: _Dealt(
                        key: ObjectKey(_cards[r * cols + c]),
                        index: r * cols + c,
                        child: SizedBox(
                          width: w,
                          height: h,
                          child: _FlipCard(card: _cards[r * cols + c], onTap: () => _tap(r * cols + c)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ---- Results ---------------------------------------------------------------

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final stars = _stars;
    final pairs = [
      for (final c in _cards)
        if (c.picture) c.sign,
    ];
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: BoxDecoration(gradient: _gameGradient, borderRadius: BorderRadius.circular(28)),
              child: Column(
                children: [
                  Mascot(size: 120, mood: MascotMood.happy, celebrateOnStart: stars >= 2),
                  const SizedBox(height: 6),
                  Text(
                    stars == 3
                        ? 'Hebat! Super memory! 🎉'
                        : stars == 2
                        ? 'Bagus! Nicely done!'
                        : 'All pairs found — keep practising!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < 3; i++)
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: Duration(milliseconds: 700 + 300 * i),
                          curve: Interval(0.35 + 0.15 * i, 1, curve: Curves.elasticOut),
                          builder: (context, t, child) => Transform.rotate(
                            angle: (1 - t) * 1.2,
                            child: Transform.scale(scale: t, child: child),
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(4, 0, 4, i == 1 ? 10 : 0),
                            child: Icon(
                              Icons.star_rounded,
                              size: i == 1 ? 64 : 50,
                              color: i < stars ? _gold : Colors.white.withValues(alpha: 0.3),
                              shadows: i < stars
                                  ? [Shadow(color: Colors.orange.withValues(alpha: 0.6), blurRadius: 16)]
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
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
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    icon: Icons.touch_app_rounded,
                    label: 'Moves',
                    value: '$_moves',
                    color: const Color(0xFF8B5CF6),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(icon: Icons.timer_rounded, label: 'Time', value: _time(_clock.elapsed), color: _sky),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(icon: Icons.layers_rounded, label: 'Level', value: _level.title, color: _teal),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Signs you matched', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            Text('Tap one to hear it', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final (i, s) in pairs.indexed) _MatchedSign(sign: s, index: i)],
            ),
            const SizedBox(height: 20),
            GlowButton(label: 'Play again', icon: Icons.replay_rounded, colors: const [_teal, _sky], onPressed: _start),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => setState(() => _phase = _Phase.setup),
              child: const Text('Change level'),
            ),
          ],
        ),
        if (stars >= 2) const Positioned.fill(child: Confetti(pieces: 50)),
      ],
    );
  }
}

// ---- Setup widgets -------------------------------------------------------------

/// Gradient banner with Bimo between two floating cards.
class _Hero extends StatefulWidget {
  const _Hero();

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_float.isAnimating) _float.repeat();
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget card(double angle, double phase, Widget face) => AnimatedBuilder(
      animation: _float,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, 6 * sin(_float.value * 2 * pi + phase)),
        child: Transform.rotate(angle: angle + 0.04 * sin(_float.value * 2 * pi + phase), child: child),
      ),
      child: Container(
        width: 58,
        height: 78,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4))],
        ),
        child: Center(child: face),
      ),
    );
    return Container(
      decoration: BoxDecoration(gradient: _gameGradient, borderRadius: BorderRadius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Soft bubbles in the background.
          Positioned(right: -30, top: -30, child: _Bubble(size: 120)),
          Positioned(left: -20, bottom: -40, child: _Bubble(size: 100)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    card(
                      -0.22,
                      0,
                      const Text(
                        'A',
                        style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Color(0xFFF43F5E)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Mascot(size: 110, mood: MascotMood.happy, celebrateOnStart: true),
                    const SizedBox(width: 6),
                    card(0.22, pi, const Icon(Icons.back_hand_rounded, size: 34, color: _teal)),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Memory Match',
                  style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 2),
                Text(
                  'Find each sign and its meaning!',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.12)),
  );
}

class _HowTo extends StatelessWidget {
  const _HowTo({required this.emoji, required this.text});

  final String emoji;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(color: _teal.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.mode, required this.count, required this.selected, required this.onTap});

  final SignMode mode;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (emoji, label, colors) = _categories[mode]!;
    return AnimatedScale(
      scale: selected ? 1 : 0.94,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutBack,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            gradient: selected ? LinearGradient(colors: colors) : null,
            color: selected ? null : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? Colors.transparent : theme.colorScheme.outline),
            boxShadow: selected
                ? [BoxShadow(color: colors.last.withValues(alpha: 0.4), blurRadius: 14, offset: const Offset(0, 6))]
                : null,
          ),
          child: Column(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: selected ? Colors.white : theme.colorScheme.onSurface,
                ),
              ),
              Text(
                '$count signs',
                style: TextStyle(
                  fontSize: 11,
                  color: selected ? Colors.white.withValues(alpha: 0.9) : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? _teal.withValues(alpha: 0.12) : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? _teal : theme.colorScheme.outline, width: selected ? 2 : 1),
          ),
          child: Row(
            children: [
              _GridPreview(level: level, active: selected),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${level.emoji} ${level.title}',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text('${level.pairs} pairs · ${level.pairs * 2} cards', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              for (var i = 0; i < 3; i++)
                Icon(Icons.star_rounded, size: 22, color: i < bestStars ? _gold : theme.colorScheme.outlineVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tiny picture of the board: one rounded block per card.
class _GridPreview extends StatelessWidget {
  const _GridPreview({required this.level, required this.active});

  final MemoryLevel level;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? _teal : Theme.of(context).colorScheme.outlineVariant;
    return SizedBox(
      width: 34,
      height: 40,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var r = 0; r < level.rows; r++)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var c = 0; c < level.columns; c++)
                  AnimatedContainer(
                    duration: Duration(milliseconds: 150 + 30 * (r * level.columns + c)),
                    width: 34 / level.columns - 2,
                    height: 40 / level.rows - 2,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

// ---- Board widgets -------------------------------------------------------------

/// Cards fly onto the table one after another when a board starts.
class _Dealt extends StatelessWidget {
  const _Dealt({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delay = 45 * index;
    const fly = 420;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: delay + fly),
      curve: Interval(delay / (delay + fly), 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, 60 * (1 - t)),
          child: Transform.rotate(angle: (1 - t) * (index.isEven ? -0.3 : 0.3), child: child),
        ),
      ),
      child: child,
    );
  }
}

/// A card that turns over in 3D, lifting while it turns. Shakes on a wrong
/// pair; pops with a burst of stars when matched.
class _FlipCard extends StatefulWidget {
  const _FlipCard({required this.card, required this.onTap});

  final _Card card;
  final VoidCallback onTap;

  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard> with TickerProviderStateMixin {
  late final _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));

  // The card object is shared and changed in place, so remember what we showed.
  late bool _faceUp = widget.card.faceUp;
  late bool _matched = widget.card.matched;
  late int _shakes = widget.card.shakes;

  @override
  void initState() {
    super.initState();
    _flip.value = _faceUp ? 1 : 0;
  }

  @override
  void didUpdateWidget(_FlipCard old) {
    super.didUpdateWidget(old);
    final card = widget.card;
    if (card.faceUp != _faceUp) {
      _faceUp = card.faceUp;
      _faceUp ? _flip.forward() : _flip.reverse();
    }
    if (card.matched && !_matched) _pop.forward(from: 0);
    _matched = card.matched;
    if (card.shakes != _shakes) {
      _shakes = card.shakes;
      _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    _shake.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([_flip, _shake, _pop]),
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_flip.value);
          final lift = 1 + 0.08 * sin(pi * t);
          final pop = 1 + 0.12 * sin(pi * Curves.easeOut.transform(_pop.value.clamp(0, 0.6) / 0.6));
          final shakeX = sin(_shake.value * pi * 6) * 7 * (1 - _shake.value);
          final showFront = t >= 0.5;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Transform.translate(
                  offset: Offset(shakeX, 0),
                  child: Transform.scale(
                    scale: lift * pop,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0015) // perspective
                        ..rotateY(pi * t),
                      child: showFront
                          ? Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.rotationY(pi), // un-mirror the front
                              child: _CardFront(card: widget.card, wrong: _shake.isAnimating),
                            )
                          : const _CardBack(),
                    ),
                  ),
                ),
              ),
              if (_pop.isAnimating)
                Positioned.fill(
                  child: IgnorePointer(child: _Burst(progress: _pop)),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CardBack extends StatelessWidget {
  const _CardBack();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: _gameGradient,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: _sky.withValues(alpha: 0.35), blurRadius: 6, offset: const Offset(0, 3))],
      ),
      child: CustomPaint(
        painter: _BackPatternPainter(),
        child: Center(
          child: FractionallySizedBox(
            widthFactor: 0.48,
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  shape: BoxShape.circle,
                  boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
                ),
                child: const FractionallySizedBox(
                  widthFactor: 0.6,
                  child: FittedBox(child: Icon(Icons.back_hand_rounded, color: _teal)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Diagonal stripes and a dashed inner frame on the card back.
class _BackPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(14)));
    final stripe = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 6;
    for (var x = -size.height; x < size.width; x += 16) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripe);
    }
    canvas.restore();
    final frame = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final inner = RRect.fromRectAndRadius(rect.deflate(5), const Radius.circular(10));
    for (final metric in (Path()..addRRect(inner)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 5), frame);
      }
    }
  }

  @override
  bool shouldRepaint(_BackPatternPainter old) => false;
}

class _CardFront extends StatelessWidget {
  const _CardFront({required this.card, required this.wrong});

  final _Card card;

  /// Flashes red while it shakes.
  final bool wrong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
      content = Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color.withValues(alpha: 0.10), color.withValues(alpha: 0.24)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: FittedBox(
                child: Text(
                  word ? sign.malay : sign.label,
                  style: TextStyle(fontSize: word ? 22 : 46, fontWeight: FontWeight.w900, color: color),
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
    final borderColor = card.matched
        ? _green
        : wrong
        ? const Color(0xFFEF4444)
        : theme.colorScheme.outline;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: card.matched || wrong ? 3 : 1),
        boxShadow: [
          BoxShadow(
            color: card.matched ? _green.withValues(alpha: 0.5) : Colors.black12,
            blurRadius: card.matched ? 14 : 4,
            offset: card.matched ? Offset.zero : const Offset(0, 2),
          ),
        ],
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
              child: CircleAvatar(
                radius: 11,
                backgroundColor: Colors.white,
                child: Icon(Icons.check_circle_rounded, color: _green, size: 22),
              ),
            ),
        ],
      ),
    );
  }
}

/// Stars and sparkles flying out of a card that was just matched.
class _Burst extends StatelessWidget {
  const _Burst({required this.progress});

  final Animation<double> progress;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _BurstPainter(progress));
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;
  static const _count = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOut.transform(progress.value);
    final fade = (1 - progress.value).clamp(0.0, 1.0);
    final center = size.center(Offset.zero);
    final reach = size.shortestSide * 0.85;
    final paint = Paint();
    for (var i = 0; i < _count; i++) {
      final angle = i / _count * 2 * pi + (i.isEven ? 0.2 : 0);
      final dist = reach * t * (i.isEven ? 1 : 0.7);
      final p = center + Offset(cos(angle), sin(angle)) * dist;
      paint.color = (i % 3 == 0 ? _gold : (i % 3 == 1 ? _green : _sky)).withValues(alpha: fade);
      _star(canvas, p, (i.isEven ? 6.0 : 4.0) * (1 - t * 0.4), paint);
    }
  }

  void _star(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final rr = i.isEven ? r : r * 0.45;
      final p = c + Offset(cos(a), sin(a)) * rr;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), paint);
  }

  @override
  bool shouldRepaint(_BurstPainter old) => false;
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// "🔥 x3" after matches in a row; pops each time it grows.
class _ComboBadge extends StatelessWidget {
  const _ComboBadge({required this.combo});

  final int combo;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      transitionBuilder: (child, a) => ScaleTransition(
        scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
        child: child,
      ),
      child: combo < 2
          ? const SizedBox.shrink()
          : Container(
              key: ValueKey(combo),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFF43F5E)]),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '🔥 Combo x$combo',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12),
              ),
            ),
    );
  }
}

/// Pairs found, as a gradient bar that slides forward.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.found, required this.pairs});

  final int found;
  final int pairs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 12,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
            ),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: found / pairs),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v.clamp(0, 1),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [_teal, _green]),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$found/$pairs',
          style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900, color: _teal),
        ),
      ],
    );
  }
}

// ---- Results widgets -----------------------------------------------------------

class _StatTile extends StatelessWidget {
  const _StatTile({required this.icon, required this.label, required this.value, required this.color});

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 4),
          FittedBox(
            child: Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, color: color),
            ),
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// A small card with the sign's picture and name; pops in, tap to hear it.
class _MatchedSign extends StatelessWidget {
  const _MatchedSign({required this.sign, required this.index});

  final Sign sign;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = LearnStyle.topic(sign.topicTitle).color;
    final delay = 600 + 70 * index;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: delay + 400),
      curve: Interval(delay / (delay + 400), 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(scale: 0.5 + 0.5 * t, child: child),
      ),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withValues(alpha: 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Speech.instance.speak(sign.spoken),
          child: SizedBox(
            width: 74,
            child: Column(
              children: [
                SizedBox(height: 56, width: 74, child: SignImage(sign, fit: BoxFit.cover, decodeWidth: 74)),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                  child: Text(
                    sign.mode == SignMode.word ? sign.malay : sign.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800, color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
