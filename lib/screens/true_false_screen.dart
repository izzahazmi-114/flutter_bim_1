import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/duel_service.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../services/true_false_game.dart';
import '../services/user_data.dart';
import '../widgets/confetti.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';
import 'duel_result_screen.dart';

const _green = Color(0xFF22C55E);
const _red = Color(0xFFEF4444);
const _teal = Color(0xFF0D9488);
const _indigo = Color(0xFF4F46E5);
const _gradient = LinearGradient(colors: [_teal, _indigo], begin: Alignment.topLeft, end: Alignment.bottomRight);

/// Does the sign match the word? Swipe right for true, left for false.
/// As many as possible in 60 seconds; wrong answers cost 3 seconds.
class TrueFalseScreen extends StatefulWidget {
  const TrueFalseScreen({super.key, this.duel});

  /// Play this Friend Duel's cards (same order for both players).
  final Duel? duel;

  @override
  State<TrueFalseScreen> createState() => _TrueFalseScreenState();
}

enum _Phase { loading, intro, countdown, playing, over }

class _TrueFalseScreenState extends State<TrueFalseScreen> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  /// Seconds left, for the time bar (updated every frame without rebuilding the screen).
  final _time = ValueNotifier<double>(TrueFalseGame.seconds.toDouble());

  Map<String, Sign> _signs = {};
  _Phase _phase = _Phase.loading;
  TrueFalseGame? _game;
  int _countdown = 3;
  bool _newBest = false;

  /// Last answer, to flash ✓ / ✗ and the points (key changes per answer).
  ({bool right, int points, int n})? _flash;

  bool get _isDuel => widget.duel != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await SignRepository.instance.all();
    if (!mounted) return;
    setState(() {
      _signs = {for (final s in all) s.key: s};
      _phase = _Phase.intro;
    });
    if (_isDuel) _start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final cards = _isDuel ? widget.duel!.tfCards : await TrueFalseGame.makeCards(_signs.values.toList());
    if (!mounted || cards.isEmpty) return;
    for (final c in cards.take(20)) {
      final s = _signs[c.sign];
      if (s != null && s.hasImage) precacheImage(s.imageProvider, context);
    }
    final game = TrueFalseGame(cards);
    _time.value = game.timeLeft;
    setState(() {
      _game = game;
      _newBest = false;
      _flash = null;
      _phase = _Phase.countdown;
    });
    for (var i = 3; i > 0; i--) {
      if (!mounted || _game != game) return;
      setState(() => _countdown = i);
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    if (!mounted || _game != game) return;
    setState(() => _phase = _Phase.playing);
    _lastTick = Duration.zero;
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final game = _game;
    if (game == null) return;
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    game.tick(dt);
    _time.value = game.timeLeft;
    if (game.over) _finish();
  }

  void _answer(bool saysTrue) {
    final game = _game;
    if (game == null || _phase != _Phase.playing) return;
    final r = game.answer(saysTrue: saysTrue);
    if (r.right) {
      Sfx.play(Sound.correct);
    } else {
      Sfx.play(Sound.wrong);
      HapticFeedback.mediumImpact();
    }
    _time.value = game.timeLeft;
    setState(() => _flash = (right: r.right, points: r.points, n: game.index));
    if (game.over) _finish();
  }

  Future<void> _finish() async {
    if (_phase != _Phase.playing) return;
    _ticker.stop();
    final game = _game!;
    setState(() => _phase = _Phase.over);
    final best = UserData.instance.recordTrueFalse(score: game.score, correct: game.correct);
    Sfx.play(Sound.complete);
    if (_isDuel) {
      await _sendDuel(game);
      return;
    }
    setState(() => _newBest = best);
  }

  /// Duel mode: save the score, then show who won.
  Future<void> _sendDuel(TrueFalseGame game) async {
    final duel = widget.duel!;
    while (mounted) {
      try {
        await DuelService.submitGame(
          duel.id,
          score: game.score,
          timeMs: TrueFalseGame.seconds * 1000,
          stats: {'correct': game.correct, 'wrong': game.wrong, 'bestStreak': game.bestStreak},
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
    UserData.instance.countDuelPlayed();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DuelResultScreen(duelId: duel.id)));
  }

  /// Leaving a duel early ends the round with the score so far.
  Future<void> _leaveDuel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave the duel?'),
        content: const Text('Your score so far will be saved.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep playing')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Leave')),
        ],
      ),
    );
    if (ok == true && mounted && _game != null) {
      _ticker.stop();
      setState(() => _phase = _Phase.over);
      await _sendDuel(_game!);
    }
  }

  // ---- UI --------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final inGame = _phase == _Phase.countdown || _phase == _Phase.playing;
    return PopScope(
      canPop: !_isDuel || !inGame,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leaveDuel();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_isDuel ? '⚔️ True or False Duel' : '✅ True or False')),
        body: SafeArea(
          child: switch (_phase) {
            _Phase.loading => const Center(child: CircularProgressIndicator()),
            _Phase.intro => _isDuel ? const Center(child: CircularProgressIndicator()) : _intro(context),
            _Phase.over when _isDuel => const Center(child: CircularProgressIndicator()),
            _Phase.over => _results(context),
            _ => _play(context),
          },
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
        const _Hero(),
        const SizedBox(height: 16),
        for (final (emoji, text) in [
          ('👉', 'Swipe right (or tap ✓) if the sign matches the word'),
          ('👈', 'Swipe left (or tap ✗) if it doesn\'t'),
          ('🔥', 'Right answers in a row score more'),
          ('⏱', '${TrueFalseGame.seconds} seconds — a mistake costs ${TrueFalseGame.penalty} s'),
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
        if (data.trueFalseBest > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '🏆 Best: ${data.trueFalseBest} points · ${data.trueFalseBestCorrect} right',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        const SizedBox(height: 18),
        GlowButton(label: 'Play', icon: Icons.play_arrow_rounded, colors: const [_teal, _indigo], onPressed: _start),
      ],
    );
  }

  Widget _play(BuildContext context) {
    final game = _game!;
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<double>(
                  valueListenable: _time,
                  builder: (context, left, _) {
                    final f = left / TrueFalseGame.seconds;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '⏱ ${left.ceil()} s',
                          style: TextStyle(fontWeight: FontWeight.w900, color: f < 0.2 ? _red : null),
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: f,
                            minHeight: 10,
                            color: Color.lerp(_red, _green, f),
                            backgroundColor: theme.colorScheme.surfaceContainerHighest,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              _StreakBadge(streak: game.streak),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(gradient: _gradient, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  '⭐ ${game.score}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // The next card waits underneath.
                Transform.translate(
                  offset: const Offset(0, 14),
                  child: Transform.scale(
                    scale: 0.93,
                    child: Opacity(
                      opacity: 0.6,
                      child: _CardFace(card: game.next, signs: _signs),
                    ),
                  ),
                ),
                _SwipeCard(
                  key: ValueKey('card${game.index}'),
                  enabled: _phase == _Phase.playing,
                  onAnswer: _answer,
                  child: _CardFace(card: game.current, signs: _signs, animate: true),
                ),
                if (_flash != null)
                  _Flash(key: ValueKey('flash${_flash!.n}'), right: _flash!.right, points: _flash!.points),
                if (_phase == _Phase.countdown) _Countdown(value: _countdown),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
          child: Row(
            children: [
              Expanded(
                child: _AnswerButton(
                  label: 'False',
                  icon: Icons.close_rounded,
                  color: _red,
                  onTap: () => _answer(false),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _AnswerButton(
                  label: 'True',
                  icon: Icons.check_rounded,
                  color: _green,
                  onTap: () => _answer(true),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final game = _game!;
    final good = game.correct >= 15;
    final answered = game.correct + game.wrong;
    final accuracy = answered == 0 ? 0 : (game.correct * 100 / answered).round();
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: BoxDecoration(gradient: _gradient, borderRadius: BorderRadius.circular(28)),
              child: Column(
                children: [
                  Mascot(
                    size: 110,
                    mood: game.correct == 0 ? MascotMood.oops : MascotMood.happy,
                    celebrateOnStart: good,
                  ),
                  Text(
                    good
                        ? 'Hebat! Sharp eyes! 🎉'
                        : game.correct == 0
                        ? 'Try again — you\'ve got this!'
                        : 'Bagus! Keep practising!',
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: game.score.toDouble()),
                    duration: const Duration(milliseconds: 1000),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => Text(
                      '${v.round()}',
                      style: const TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w900),
                    ),
                  ),
                  Text(
                    'points',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            XpChip(UserData.trueFalseXp(game.correct)),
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
                  child: _StatTile(emoji: '✅', label: 'Right', value: '${game.correct}', color: _green),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(emoji: '🎯', label: 'Accuracy', value: '$accuracy%', color: _indigo),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(emoji: '🔥', label: 'Best streak', value: '${game.bestStreak}', color: _teal),
                ),
              ],
            ),
            if (game.mistakes.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Learn from your mistakes',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              Text('Tap a sign to hear it', style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              for (final c in game.mistakes.take(8)) _MistakeRow(card: c, signs: _signs),
            ],
            const SizedBox(height: 18),
            GlowButton(
              label: 'Play again',
              icon: Icons.replay_rounded,
              colors: const [_teal, _indigo],
              onPressed: _start,
            ),
          ],
        ),
        if (good) const Positioned.fill(child: Confetti(pieces: 50)),
      ],
    );
  }
}

/// What a card's meaning says: "Letter A", "Number 3" or the word.
String _meaning(Sign? s) => switch (s?.mode) {
  SignMode.alphabet => 'Letter ${s!.label}',
  SignMode.number => 'Number ${s!.label}',
  SignMode.word => s!.malay.toUpperCase(),
  null => '?',
};

/// The card: the sign's picture and the (maybe wrong) meaning under it.
class _CardFace extends StatelessWidget {
  const _CardFace({required this.card, required this.signs, this.animate = false});

  final TfCard card;
  final Map<String, Sign> signs;

  /// Only the top card plays a moving sign.
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final sign = signs[card.sign];
    final shown = signs[card.shown];
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: _indigo.withValues(alpha: 0.25), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: sign == null
                ? const SizedBox.expand()
                : animate
                ? SignImage(sign, fit: BoxFit.cover, width: double.infinity, height: double.infinity)
                : SignImage(sign, fit: BoxFit.cover, width: double.infinity, height: double.infinity, decodeWidth: 100),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            decoration: const BoxDecoration(gradient: _gradient),
            child: Column(
              children: [
                Text(
                  'Is this…',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w700),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _meaning(shown),
                    style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900),
                  ),
                ),
                if (shown?.mode == SignMode.word)
                  Text(shown!.english, style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Drag the card left or right; let go past the edge to answer. Shows a
/// TRUE / FALSE stamp while dragging and flies off when answered.
class _SwipeCard extends StatefulWidget {
  const _SwipeCard({super.key, required this.child, required this.onAnswer, required this.enabled});

  final Widget child;
  final ValueChanged<bool> onAnswer;
  final bool enabled;

  @override
  State<_SwipeCard> createState() => _SwipeCardState();
}

class _SwipeCardState extends State<_SwipeCard> with SingleTickerProviderStateMixin {
  late final _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 250));
  double _dx = 0;
  double _from = 0;

  @override
  void initState() {
    super.initState();
    _back.addListener(() => setState(() => _dx = _from * (1 - Curves.easeOutBack.transform(_back.value))));
  }

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  void _end(double width) {
    if (_dx.abs() > width * 0.25) {
      widget.onAnswer(_dx > 0);
    } else {
      _from = _dx;
      _back.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final t = (_dx / (width * 0.25)).clamp(-1.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.85, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
      child: GestureDetector(
        onHorizontalDragUpdate: widget.enabled ? (d) => setState(() => _dx += d.delta.dx) : null,
        onHorizontalDragEnd: widget.enabled ? (_) => _end(width) : null,
        child: Transform.translate(
          offset: Offset(_dx, 0),
          child: Transform.rotate(
            angle: _dx / width * 0.4,
            child: Stack(
              children: [
                widget.child,
                if (t > 0.05)
                  Positioned(
                    left: 18,
                    top: 22,
                    child: _Stamp(text: 'TRUE', color: _green, opacity: t),
                  ),
                if (t < -0.05)
                  Positioned(
                    right: 18,
                    top: 22,
                    child: _Stamp(text: 'FALSE', color: _red, opacity: -t),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.text, required this.color, required this.opacity});

  final String text;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Transform.rotate(
        angle: text == 'TRUE' ? -0.25 : 0.25,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.85),
            border: Border.all(color: color, width: 4),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            text,
            style: TextStyle(color: color, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 2),
          ),
        ),
      ),
    );
  }
}

/// Big ✓ or ✗ popping over the card, with the points.
class _Flash extends StatelessWidget {
  const _Flash({super.key, required this.right, required this.points});

  final bool right;
  final int points;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 650),
        builder: (context, t, _) {
          final pop = Curves.elasticOut.transform((t / 0.6).clamp(0, 1));
          final fade = t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4;
          return Opacity(
            opacity: fade.clamp(0, 1),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.scale(
                  scale: pop,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: right ? _green : _red,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: (right ? _green : _red).withValues(alpha: 0.5), blurRadius: 24)],
                    ),
                    child: Icon(right ? Icons.check_rounded : Icons.close_rounded, color: Colors.white, size: 64),
                  ),
                ),
                const SizedBox(height: 6),
                Transform.translate(
                  offset: Offset(0, -20 * t),
                  child: Text(
                    right ? '+$points' : '−${TrueFalseGame.penalty} s',
                    style: TextStyle(
                      color: right ? _green : _red,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      shadows: const [Shadow(color: Colors.white, blurRadius: 8)],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StreakBadge extends StatelessWidget {
  const _StreakBadge({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, a) => ScaleTransition(
        scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
        child: child,
      ),
      child: streak < 2
          ? const SizedBox(width: 0)
          : Container(
              key: ValueKey(streak),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFF43F5E)]),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '🔥 $streak',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
              ),
            ),
    );
  }
}

class _AnswerButton extends StatelessWidget {
  const _AnswerButton({required this.label, required this.icon, required this.color, required this.onTap});

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      elevation: 4,
      shadowColor: color.withValues(alpha: 0.5),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: SizedBox(
          height: 62,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 30),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(28)),
        alignment: Alignment.center,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(value),
          tween: Tween(begin: 2, end: 1),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutBack,
          builder: (context, s, child) => Transform.scale(scale: s, child: child),
          child: Text(
            '$value',
            style: const TextStyle(color: Colors.white, fontSize: 96, fontWeight: FontWeight.w900),
          ),
        ),
      ),
    );
  }
}

/// Gradient banner with two tilted cards and Bimo.
class _Hero extends StatefulWidget {
  const _Hero();

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final _swing = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_swing.isAnimating) _swing.repeat(reverse: true);
  }

  @override
  void dispose() {
    _swing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget card(bool yes) => Container(
      width: 62,
      height: 80,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: Icon(yes ? Icons.check_rounded : Icons.close_rounded, color: yes ? _green : _red, size: 44),
    );
    return Container(
      height: 200,
      decoration: BoxDecoration(gradient: _gradient, borderRadius: BorderRadius.circular(28)),
      child: Column(
        children: [
          const SizedBox(height: 14),
          const Text(
            'True or False',
            style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: _swing,
              builder: (context, _) {
                final a = (_swing.value - 0.5) * 0.5;
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Transform.translate(
                      offset: Offset(-12 * a, 0),
                      child: Transform.rotate(angle: -0.3 + a, child: card(false)),
                    ),
                    const SizedBox(width: 10),
                    const Mascot(size: 110, mood: MascotMood.happy),
                    const SizedBox(width: 10),
                    Transform.translate(
                      offset: Offset(12 * a, 0),
                      child: Transform.rotate(angle: 0.3 + a, child: card(true)),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.emoji, required this.label, required this.value, required this.color});

  final String emoji;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, color: color),
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// A missed card: the sign and what it really means.
class _MistakeRow extends StatelessWidget {
  const _MistakeRow({required this.card, required this.signs});

  final TfCard card;
  final Map<String, Sign> signs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sign = signs[card.sign];
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        onTap: sign == null ? null : () => Speech.instance.speak(sign.spoken),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 48,
            height: 48,
            child: sign == null ? null : SignImage(sign, fit: BoxFit.cover, decodeWidth: 48),
          ),
        ),
        title: Text(_meaning(sign), style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(
          card.isTrue ? 'It was TRUE' : 'Not ${_meaning(signs[card.shown])} — it was FALSE',
          style: theme.textTheme.bodySmall,
        ),
        trailing: const Icon(Icons.volume_up_rounded),
      ),
    );
  }
}
