import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../cubits/recognition_cubit.dart';
import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/bimo_says_game.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/confetti.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

const _stage = [Color(0xFF7C3AED), Color(0xFFDB2777), Color(0xFFF97316)];
const _green = Color(0xFF22C55E);
const _red = Color(0xFFEF4444);
const _gold = Color(0xFFFACC15);

/// Simon Says with signs: Bimo shows a sequence of letters or numbers, the
/// player signs it back to the camera in order. One more sign every round.
class BimoSaysScreen extends StatefulWidget {
  const BimoSaysScreen({super.key});

  /// How long before the next sign's picture shows as a hint.
  static const hintAfter = Duration(seconds: 6);

  @override
  State<BimoSaysScreen> createState() => _BimoSaysScreenState();
}

enum _Phase { loading, intro, watch, turn, won, lost, over }

class _BimoSaysScreenState extends State<BimoSaysScreen> with SingleTickerProviderStateMixin {
  final _camera = RecognitionCubit(mode: SignMode.alphabet);
  final _bimo = MascotController();

  /// Counts down the time for the current sign (1 → 0).
  late final _clock = AnimationController(vsync: this, duration: BimoSaysGame.signTime);

  final _signs = <SignMode, Map<String, Sign>>{};
  SignMode _mode = SignMode.alphabet;
  _Phase _phase = _Phase.loading;
  bool _cameraStarted = false;

  BimoSaysGame? _game;
  SequenceTracker? _tracker;
  int _showing = -1; // index Bimo is showing while watching
  int _shown = 0; // how many he has shown so far this round
  bool _hint = false;
  bool _newBest = false;

  /// Bumped to stop a sequence that is still being shown.
  int _run = 0;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    _clock.addStatusListener((s) {
      if (s == AnimationStatus.completed && _phase == _Phase.turn) _roundLost();
    });
    _load();
  }

  Future<void> _load() async {
    final all = await SignRepository.instance.all();
    for (final mode in [SignMode.alphabet, SignMode.number]) {
      _signs[mode] = {
        for (final s in all)
          // J and Z need a movement the handshape model can't follow.
          if (s.mode == mode && s.recognizable && !(mode == SignMode.alphabet && 'JZ'.contains(s.label))) s.label: s,
      };
    }
    if (!mounted) return;
    for (final s in _signs.values.expand((m) => m.values)) {
      precacheImage(s.imageProvider, context);
    }
    setState(() => _phase = _Phase.intro);
  }

  @override
  void dispose() {
    _run++;
    _hintTimer?.cancel();
    _clock.dispose();
    _camera.close();
    super.dispose();
  }

  Map<String, Sign> get _current => _signs[_mode] ?? const {};

  // ---- Game flow -------------------------------------------------------------

  Future<void> _start() async {
    final game = BimoSaysGame(labels: _current.keys.toList());
    setState(() {
      _game = game;
      _newBest = false;
      _showing = -1;
      _phase = _Phase.watch;
    });
    if (!_cameraStarted || !(_camera.state.permission?.isGranted ?? false)) {
      await _camera.start();
      _cameraStarted = true;
    }
    if (!mounted) return;
    if (!(_camera.state.permission?.isGranted ?? false)) {
      setState(() => _phase = _Phase.intro);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bimo Says needs the camera. Allow camera access, then play again.')),
      );
      return;
    }
    await _camera.setMode(_mode);
    _watch();
  }

  /// Bimo shows the sequence, one sign at a time.
  Future<void> _watch() async {
    final run = ++_run;
    final game = _game!;
    setState(() {
      _phase = _Phase.watch;
      _showing = -1;
      _shown = 0;
    });
    await Future<void>.delayed(const Duration(milliseconds: 800));
    for (var i = 0; i < game.sequence.length; i++) {
      if (!mounted || run != _run) return;
      setState(() {
        _showing = i;
        _shown = i + 1;
      });
      HapticFeedback.selectionClick();
      await Future<void>.delayed(game.showTime);
      if (!mounted || run != _run) return;
      setState(() => _showing = -1);
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    if (!mounted || run != _run) return;
    _camera.reset();
    setState(() {
      _tracker = game.attempt();
      _phase = _Phase.turn;
    });
    _restartClock();
  }

  void _restartClock() {
    _clock.forward(from: 0);
    _hintTimer?.cancel();
    setState(() => _hint = false);
    _hintTimer = Timer(BimoSaysScreen.hintAfter, () {
      if (mounted && _phase == _Phase.turn) setState(() => _hint = true);
    });
  }

  void _onSign(String? label) {
    final tracker = _tracker;
    if (_phase != _Phase.turn || tracker == null || !tracker.add(label)) return;
    Sfx.play(Sound.correct);
    HapticFeedback.lightImpact();
    if (tracker.finished) {
      _roundWon();
    } else {
      _restartClock();
    }
  }

  void _roundWon() {
    _clock.stop();
    _hintTimer?.cancel();
    _game!.win();
    Sfx.play(Sound.complete);
    _bimo.celebrate();
    setState(() => _phase = _Phase.won);
    final run = ++_run;
    Timer(const Duration(milliseconds: 1700), () {
      if (mounted && run == _run) _watch();
    });
  }

  void _roundLost() {
    _clock.stop();
    _hintTimer?.cancel();
    final game = _game!..lose();
    Sfx.play(Sound.wrong);
    HapticFeedback.heavyImpact();
    setState(() => _phase = _Phase.lost);
    final run = ++_run;
    Timer(const Duration(milliseconds: 2600), () {
      if (!mounted || run != _run) return;
      game.over ? _gameOver() : _watch();
    });
  }

  /// "Show me again": costs a life.
  void _watchAgain() {
    _clock.stop();
    _hintTimer?.cancel();
    final game = _game!..lose();
    Sfx.play(Sound.wrong);
    game.over ? _gameOver() : _watch();
  }

  void _gameOver() {
    final game = _game!;
    final best = UserData.instance.recordBimoSays(_mode.name, longest: game.longest, rounds: game.rounds);
    Sfx.play(Sound.complete);
    setState(() {
      _newBest = best;
      _phase = _Phase.over;
    });
  }

  // ---- UI --------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _camera),
        BlocProvider.value(value: _camera.frames),
      ],
      child: BlocListener<RecognitionCubit, RecognitionState>(
        listenWhen: (p, c) => p.stableLabel != c.stableLabel,
        listener: (context, state) => _onSign(state.stableLabel),
        child: Scaffold(
          appBar: AppBar(title: const Text('👋 Bimo Says')),
          body: SafeArea(
            child: switch (_phase) {
              _Phase.loading => const Center(child: CircularProgressIndicator()),
              _Phase.intro => _intro(context),
              _Phase.over => _results(context),
              _ => _play(),
            },
          ),
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final theme = Theme.of(context);
    final data = UserData.instance;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _IntroHero(samples: _current.values.take(3).toList()),
        const SizedBox(height: 16),
        for (final (emoji, text) in [
          ('👀', 'Watch Bimo show some signs'),
          ('✋', 'Sign them back to the camera, in the same order'),
          ('➕', 'Every round adds one more sign'),
          ('❤️', '3 lives — run out of time and you lose one'),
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
        const SizedBox(height: 14),
        Text('Choose signs', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (i, (mode, emoji, title)) in [
              (SignMode.alphabet, '🔤', 'Letters'),
              (SignMode.number, '🔢', 'Numbers'),
            ].indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: _ModeTile(
                  emoji: emoji,
                  title: title,
                  best: data.bimoSaysBest(mode.name),
                  selected: _mode == mode,
                  onTap: () => setState(() => _mode = mode),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),
        GlowButton(
          label: 'Play',
          icon: Icons.play_arrow_rounded,
          colors: const [Color(0xFFDB2777), Color(0xFFF97316)],
          onPressed: _current.length < 2 ? null : _start,
        ),
      ],
    );
  }

  Widget _play() {
    final game = _game!;
    return Column(
      children: [
        Expanded(
          flex: 10,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            child: _StageView(
              game: game,
              phase: _phase,
              showing: _showing,
              shown: _shown,
              tracker: _tracker,
              signs: _current,
              hint: _hint,
              clock: _clock,
              bimo: _bimo,
            ),
          ),
        ),
        Expanded(
          flex: 8,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const RecognitionCamera(),
                const Positioned(top: 10, right: 10, child: _SeenSign()),
                // The camera keeps running (so it's ready), but only counts on your turn.
                if (_phase != _Phase.turn)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: 0.55),
                      child: Center(
                        child: Text(switch (_phase) {
                          _Phase.watch => '👀 Watch Bimo…',
                          _Phase.won => '🎉 Betul!',
                          _ => '❤️ −1',
                        }, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: _phase == _Phase.turn
              ? TextButton.icon(
                  onPressed: _watchAgain,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Show me again (−1 ❤️)'),
                )
              : null,
        ),
      ],
    );
  }

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final game = _game!;
    final good = game.longest >= 5;
    final shown = game.sequence.take(game.longest).toList();
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: _stage, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  Mascot(
                    size: 110,
                    mood: game.longest == 0 ? MascotMood.oops : MascotMood.happy,
                    celebrateOnStart: good,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    game.longest == 0
                        ? 'Bimo is waiting — try again!'
                        : good
                        ? 'Hebat! What a memory! 🎉'
                        : 'Bagus! Keep practising!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 6),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: game.longest.toDouble()),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => Text(
                      '${v.round()}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 56,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: Colors.black26, blurRadius: 12)],
                      ),
                    ),
                  ),
                  Text(
                    'signs in a row',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            XpChip(UserData.bimoSaysXp(game.rounds)),
            if (_newBest)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Center(
                  child: Chip(
                    avatar: Icon(Icons.emoji_events, color: Colors.amber),
                    label: Text('New record!'),
                  ),
                ),
              ),
            if (shown.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Your longest sequence', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (i, label) in shown.indexed) _SignChip(sign: _current[label], label: label, index: i),
                ],
              ),
            ],
            const SizedBox(height: 20),
            GlowButton(
              label: 'Play again',
              icon: Icons.replay_rounded,
              colors: const [Color(0xFFDB2777), Color(0xFFF97316)],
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
        if (good) const Positioned.fill(child: Confetti(pieces: 50)),
      ],
    );
  }
}

// ---- Stage ---------------------------------------------------------------------

/// Bimo on a colourful stage with a speech bubble, the sequence slots and
/// the time bar.
class _StageView extends StatelessWidget {
  const _StageView({
    required this.game,
    required this.phase,
    required this.showing,
    required this.shown,
    required this.tracker,
    required this.signs,
    required this.hint,
    required this.clock,
    required this.bimo,
  });

  final BimoSaysGame game;
  final _Phase phase;
  final int showing;
  final int shown;
  final SequenceTracker? tracker;
  final Map<String, Sign> signs;
  final bool hint;
  final Animation<double> clock;
  final MascotController bimo;

  @override
  Widget build(BuildContext context) {
    final turn = phase == _Phase.turn;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: _stage, begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
          ),
          // Spotlight from above.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -1.2),
                radius: 1.1,
                colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              children: [
                _Hud(game: game),
                Expanded(
                  child: Row(
                    children: [
                      Mascot(
                        size: 104,
                        controller: bimo,
                        mood: switch (phase) {
                          _Phase.won => MascotMood.happy,
                          _Phase.lost => MascotMood.oops,
                          _ => MascotMood.idle,
                        },
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: _Bubble(child: _bubbleContent())),
                    ],
                  ),
                ),
                _Slots(
                  sequence: game.sequence,
                  phase: phase,
                  showing: showing,
                  shown: shown,
                  done: tracker?.done ?? 0,
                  // After a win the sequence already has the next sign; hide it.
                  visible: phase == _Phase.won ? game.sequence.length - 1 : game.sequence.length,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 8,
                  child: turn
                      ? AnimatedBuilder(
                          animation: clock,
                          builder: (context, _) {
                            final left = 1 - clock.value;
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: left,
                                backgroundColor: Colors.white24,
                                color: left < 0.3 ? _red : Colors.white,
                              ),
                            );
                          },
                        )
                      : null,
                ),
              ],
            ),
          ),
          if (phase == _Phase.won)
            const Positioned.fill(child: Confetti(pieces: 35, duration: Duration(milliseconds: 1700))),
        ],
      ),
    );
  }

  Widget _bubbleContent() {
    switch (phase) {
      case _Phase.watch:
        if (showing < 0) {
          return const _BubbleText(key: ValueKey('watch'), big: '👀', small: 'Watch me!');
        }
        final label = game.sequence[showing];
        return _ShownSign(key: ValueKey('show$showing'), sign: signs[label], label: label);
      case _Phase.turn:
        final next = tracker?.next;
        if (hint && next != null) {
          return _ShownSign(key: ValueKey('hint$next'), sign: signs[next], label: 'Hint', faded: true);
        }
        return _BubbleText(
          key: ValueKey('turn${tracker?.done}'),
          big: '✋',
          small: 'Your turn!\nSign #${(tracker?.done ?? 0) + 1}',
        );
      case _Phase.won:
        return const _BubbleText(key: ValueKey('won'), big: '🎉', small: 'Betul!\nOne more sign…');
      case _Phase.lost:
        // Show the sign that was missed, so the player learns it.
        final missed = tracker?.next;
        if (missed != null) {
          return _ShownSign(key: ValueKey('missed$missed'), sign: signs[missed], label: 'It was $missed');
        }
        return const _BubbleText(key: ValueKey('lost'), big: '😮', small: 'Oops!');
      default:
        return const SizedBox.shrink();
    }
  }
}

class _Hud extends StatelessWidget {
  const _Hud({required this.game});

  final BimoSaysGame game;

  @override
  Widget build(BuildContext context) {
    Widget pill(Widget child) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(999)),
      child: child,
    );
    return Row(
      children: [
        pill(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                AnimatedScale(
                  scale: i < game.lives ? 1 : 0.7,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  child: Text(i < game.lives ? '❤️' : '🤍', style: const TextStyle(fontSize: 15)),
                ),
            ],
          ),
        ),
        const Spacer(),
        pill(
          Text(
            'Round ${game.rounds + 1}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}

/// White speech bubble with a tail pointing at Bimo; its content pops in.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -10,
          top: 0,
          bottom: 0,
          child: Center(
            child: CustomPaint(size: const Size(14, 22), painter: _TailPainter()),
          ),
        ),
        Container(
          constraints: const BoxConstraints.expand(),
          margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 4))],
          ),
          clipBehavior: Clip.antiAlias,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, a) => ScaleTransition(
              scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
              child: FadeTransition(opacity: a, child: child),
            ),
            child: child,
          ),
        ),
      ],
    );
  }
}

class _TailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width, 0)
      ..lineTo(0, size.height / 2)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_TailPainter old) => false;
}

class _BubbleText extends StatelessWidget {
  const _BubbleText({super.key, required this.big, required this.small});

  final String big;
  final String small;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(big, style: const TextStyle(fontSize: 40)),
          const SizedBox(height: 4),
          Text(
            small,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF6D28D9), fontSize: 16, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

/// The sign Bimo is showing: its picture and name.
class _ShownSign extends StatelessWidget {
  const _ShownSign({super.key, required this.sign, required this.label, this.faded = false});

  final Sign? sign;
  final String label;

  /// For hints: lighter, so it's clear Bimo isn't showing a new sign.
  final bool faded;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: faded ? 0.6 : 1,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: sign == null ? const SizedBox.expand() : SignImage(sign!, fit: BoxFit.cover, decodeWidth: 220),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: faded ? Colors.grey.shade600 : const Color(0xFFDB2777),
                fontSize: faded ? 16 : 30,
                fontWeight: FontWeight.w900,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One bubble per sign in the sequence: lights up while shown, turns green
/// with the sign once signed back, and reveals the answer after a miss.
class _Slots extends StatelessWidget {
  const _Slots({
    required this.sequence,
    required this.phase,
    required this.showing,
    required this.shown,
    required this.done,
    required this.visible,
  });

  final List<String> sequence;
  final _Phase phase;
  final int showing;
  final int shown;
  final int done;
  final int visible;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [for (var i = 0; i < visible; i++) _slot(i)],
    );
  }

  Widget _slot(int i) {
    final label = sequence[i];
    var color = Colors.white.withValues(alpha: 0.18);
    var border = Colors.white.withValues(alpha: 0.5);
    String text = '?';
    var scale = 1.0;
    switch (phase) {
      case _Phase.watch:
        if (i == showing) {
          color = _gold;
          border = Colors.white;
          text = '';
          scale = 1.25;
        } else if (i < shown) {
          color = Colors.white.withValues(alpha: 0.35);
          text = '';
        }
      case _Phase.turn:
        if (i < done) {
          color = _green;
          border = Colors.white;
          text = label;
        } else if (i == done) {
          border = Colors.white;
          scale = 1.15;
        }
      case _Phase.won:
        color = _green;
        border = Colors.white;
        text = label;
      case _Phase.lost:
        color = i < done ? _green : (i == done ? _red : Colors.white.withValues(alpha: 0.3));
        border = Colors.white;
        text = label;
      default:
        break;
    }
    return AnimatedScale(
      scale: scale,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: border, width: 2),
          boxShadow: color == _gold ? [BoxShadow(color: _gold.withValues(alpha: 0.7), blurRadius: 12)] : null,
        ),
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Text(
              text,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sign the camera sees right now, over the camera view.
class _SeenSign extends StatelessWidget {
  const _SeenSign();

  @override
  Widget build(BuildContext context) {
    final label = context.select((RecognitionCubit c) => c.state.stableLabel);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
      child: label == null
          ? const SizedBox.shrink()
          : Container(
              key: ValueKey(label),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFDB2777), Color(0xFFF97316)]),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '✋ $label',
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
              ),
            ),
    );
  }
}

// ---- Intro & results bits ----------------------------------------------------

/// Stage banner: Bimo's bubble cycles through a few sample signs.
class _IntroHero extends StatefulWidget {
  const _IntroHero({required this.samples});

  final List<Sign> samples;

  @override
  State<_IntroHero> createState() => _IntroHeroState();
}

class _IntroHeroState extends State<_IntroHero> {
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 1300), (_) {
      if (mounted && widget.samples.isNotEmpty) setState(() => _i = (_i + 1) % widget.samples.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sample = widget.samples.isEmpty ? null : widget.samples[_i % widget.samples.length];
    return Container(
      height: 210,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: _stage, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(28),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
      child: Column(
        children: [
          const Text(
            'Bimo Says',
            style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Row(
              children: [
                const Mascot(size: 110, mood: MascotMood.happy, celebrateOnStart: true),
                const SizedBox(width: 8),
                Expanded(
                  child: _Bubble(
                    child: sample == null
                        ? const SizedBox.shrink()
                        : _ShownSign(key: ValueKey(sample.label), sign: sample, label: sample.label),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.emoji,
    required this.title,
    required this.best,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final String title;
  final int best;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedScale(
      scale: selected ? 1 : 0.95,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutBack,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            gradient: selected ? const LinearGradient(colors: [Color(0xFFDB2777), Color(0xFFF97316)]) : null,
            color: selected ? null : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? Colors.transparent : theme.colorScheme.outline),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: const Color(0xFFDB2777).withValues(alpha: 0.4),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Column(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 28)),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: selected ? Colors.white : theme.colorScheme.onSurface,
                ),
              ),
              Text(
                best > 0 ? 'Best: $best in a row' : 'Not played yet',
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

/// A sign from the longest sequence, popping in one after another.
class _SignChip extends StatelessWidget {
  const _SignChip({required this.sign, required this.label, required this.index});

  final Sign? sign;
  final String label;
  final int index;

  @override
  Widget build(BuildContext context) {
    final delay = 500 + 80 * index;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: delay + 350),
      curve: Interval(delay / (delay + 350), 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(scale: 0.5 + 0.5 * t, child: child),
      ),
      child: Container(
        width: 56,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFDB2777).withValues(alpha: 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            SizedBox(
              width: 56,
              height: 44,
              child: sign == null ? null : SignImage(sign!, fit: BoxFit.cover, decodeWidth: 56),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                label,
                style: const TextStyle(color: Color(0xFFDB2777), fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
