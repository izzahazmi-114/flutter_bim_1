import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../cubits/recognition_cubit.dart';
import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/defender_game.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/confetti.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

const _space1 = Color(0xFF0F172A);
const _space2 = Color(0xFF312E81);
const _laser = Color(0xFF22D3EE);
const _fire = Color(0xFFF97316);
const _danger = Color(0xFFEF4444);
const _gold = Color(0xFFFACC15);

/// Letters fall from space; fingerspell a letter to the camera and Bimo
/// blasts it with a laser before it lands. Three lives; it gets faster.
class SignDefenderScreen extends StatefulWidget {
  const SignDefenderScreen({super.key});

  @override
  State<SignDefenderScreen> createState() => _SignDefenderScreenState();
}

enum _Phase { loading, intro, countdown, playing, over }

class _SignDefenderScreenState extends State<SignDefenderScreen> with SingleTickerProviderStateMixin {
  final _camera = RecognitionCubit(mode: SignMode.alphabet);
  final _bimo = MascotController();
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  Map<String, Sign> _letters = {};
  _Phase _phase = _Phase.loading;
  DefenderGame? _game;
  int _countdown = 3;
  bool _hints = true;
  bool _cameraStarted = false;
  bool _newBest = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final signs = await SignRepository.instance.all();
    // J and Z are signed with a movement the handshape model can't follow.
    final letters = {
      for (final s in signs)
        if (s.mode == SignMode.alphabet && s.recognizable && s.label.length == 1 && !'JZ'.contains(s.label)) s.label: s,
    };
    if (!mounted) return;
    for (final s in letters.values) {
      precacheImage(s.imageProvider, context);
    }
    setState(() {
      _letters = letters;
      _phase = _Phase.intro;
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _game?.dispose();
    _camera.close();
    super.dispose();
  }

  // ---- Game flow -------------------------------------------------------------

  Future<void> _start() async {
    _game?.dispose();
    final game = DefenderGame(letters: _letters.keys.toList())..onGround = _onGround;
    setState(() {
      _game = game;
      _newBest = false;
      _countdown = 3;
      _phase = _Phase.countdown;
    });
    if (!_cameraStarted || !(_camera.state.permission?.isGranted ?? false)) {
      await _camera.start();
      _cameraStarted = true;
    } else {
      _camera.reset();
    }
    if (!mounted) return;
    if (!(_camera.state.permission?.isGranted ?? false)) {
      setState(() => _phase = _Phase.intro);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign Defender needs the camera. Allow camera access, then launch again.')),
      );
      return;
    }
    // 3, 2, 1 while the camera warms up.
    for (var i = 3; i > 0; i--) {
      if (!mounted || _game != game) return;
      setState(() => _countdown = i);
      await Future<void>.delayed(const Duration(milliseconds: 800));
    }
    if (!mounted || _game != game) return;
    setState(() => _phase = _Phase.playing);
    _lastTick = Duration.zero;
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final game = _game;
    if (game == null) return;
    // At most 50 ms per step, so a hiccup doesn't teleport the meteors.
    final dt = min(0.05, (elapsed - _lastTick).inMicroseconds / 1e6);
    _lastTick = elapsed;
    game.update(dt);
    if (game.over) _gameOver();
  }

  void _onSign(String? label) {
    final game = _game;
    if (_phase != _Phase.playing || game == null) return;
    if (game.sign(label) != null) {
      Sfx.play(Sound.correct);
      _bimo.celebrate();
    }
  }

  void _onGround() {
    Sfx.play(Sound.wrong);
    HapticFeedback.heavyImpact();
  }

  void _gameOver() {
    _ticker.stop();
    final game = _game!;
    final best = UserData.instance.recordDefender(score: game.score, letters: game.blasted);
    Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      Sfx.play(Sound.complete);
      setState(() {
        _newBest = best;
        _phase = _Phase.over;
      });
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
          appBar: AppBar(title: const Text('🚀 Sign Defender')),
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
    final best = UserData.instance.defenderBestScore;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _IntroHero(sample: _letters['A']),
        const SizedBox(height: 16),
        for (final (emoji, text) in [
          ('☄️', 'Letters fall from space'),
          ('✋', 'Fingerspell a letter to the camera to blast it'),
          ('❤️', 'Don\'t let them land — you have 3 lives'),
          ('⚡', 'Every ${DefenderGame.perLevel} letters it gets faster'),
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
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: SwitchListTile(
            value: _hints,
            onChanged: (v) => setState(() => _hints = v),
            title: const Text('Show sign pictures'),
            subtitle: const Text('Easier: each letter shows its handshape'),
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
          colors: const [_fire, Color(0xFFEC4899)],
          label: 'Launch!',
          icon: Icons.rocket_launch_rounded,
          onPressed: _letters.isEmpty ? null : _start,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Tip: good light, and keep your hand inside the frame.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _play() {
    final game = _game!;
    return Column(
      children: [
        Expanded(
          flex: 11,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Arena(game: game, letters: _letters, hints: _hints, bimo: _bimo),
                  if (_phase == _Phase.countdown) _Countdown(value: _countdown),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          flex: 8,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const RecognitionCamera(),
                const Positioned(top: 10, right: 10, child: _SeenLetter()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final game = _game!;
    final good = game.blasted >= 10;
    final letters = game.history.toSet().toList()..sort();
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_space1, _space2],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  Mascot(
                    size: 110,
                    mood: game.blasted == 0 ? MascotMood.oops : MascotMood.happy,
                    celebrateOnStart: good,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    game.blasted == 0
                        ? 'The letters got through! Try again'
                        : good
                        ? 'Hebat! Earth is safe! 🌍'
                        : 'Nice defending — keep practising!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: game.score.toDouble()),
                    duration: const Duration(milliseconds: 1200),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => Text(
                      '${v.round()}',
                      style: const TextStyle(
                        color: _gold,
                        fontSize: 52,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: _fire, blurRadius: 18)],
                      ),
                    ),
                  ),
                  Text('points', style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
                ],
              ),
            ),
            XpChip(UserData.defenderXp(game.blasted)),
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
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _StatTile(emoji: '💥', label: 'Blasted', value: '${game.blasted}'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(emoji: '⚡', label: 'Level', value: '${game.level}'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(emoji: '🔥', label: 'Best combo', value: '${game.bestCombo}'),
                ),
              ],
            ),
            if (letters.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Letters you signed', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final l in letters)
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const RadialGradient(colors: [Color(0xFFFDE68A), _fire]),
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: _fire.withValues(alpha: 0.4), blurRadius: 6)],
                      ),
                      child: Text(
                        l,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            GlowButton(
              colors: const [_fire, Color(0xFFEC4899)],
              label: 'Play again',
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
        if (good) const Positioned.fill(child: Confetti(pieces: 50)),
      ],
    );
  }
}

// ---- Arena ---------------------------------------------------------------------

/// The space scene: twinkling stars, falling letters, Bimo on the shield,
/// lasers, explosions and the score. Repaints every frame from [game].
class _Arena extends StatelessWidget {
  const _Arena({required this.game, required this.letters, required this.hints, required this.bimo});

  final DefenderGame game;
  final Map<String, Sign> letters;
  final bool hints;
  final MascotController bimo;

  static const _groundHeight = 64.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final groundY = size.height - _groundHeight;
        return ListenableBuilder(
          listenable: game,
          builder: (context, _) {
            final t = game.time;
            final hitAge = game.lastGroundHit == null ? 99.0 : t - game.lastGroundHit!;
            final shake = hitAge < 0.4 ? sin(hitAge * 70) * 8 * (1 - hitAge / 0.4) : 0.0;
            final recentHit = game.blasts.where((b) => b.kind == BlastKind.hit && t - b.born < 0.8).isNotEmpty;
            final bimoCenter = Offset(size.width / 2, groundY - 8);
            return Transform.translate(
              offset: Offset(shake, 0),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: CustomPaint(painter: _SpacePainter(t))),
                  // Ground: a glowing shield line, red for a moment when hit.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: groundY,
                    bottom: 0,
                    child: _Ground(hit: hitAge < 0.5),
                  ),
                  for (final m in game.meteors)
                    Positioned(
                      left: m.x * size.width - _MeteorView.size / 2,
                      top: m.y * groundY - _MeteorView.size / 2,
                      child: _MeteorView(
                        letter: m.letter,
                        sign: hints ? letters[m.letter] : null,
                        danger: m.y > 0.72,
                        wobble: sin(t * 3 + m.id) * 0.12,
                      ),
                    ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _FxPainter(game, groundY: groundY, from: bimoCenter),
                      ),
                    ),
                  ),
                  for (final b in game.blasts)
                    if (b.kind == BlastKind.hit && t - b.born < 0.9)
                      _Popup(blast: b, age: t - b.born, size: size, groundY: groundY),
                  for (final b in game.blasts)
                    if (b.kind == BlastKind.levelUp && t - b.born < 1.5) _LevelUp(level: game.level, age: t - b.born),
                  Positioned(
                    left: size.width / 2 - 34,
                    top: groundY - 62,
                    child: Mascot(
                      size: 72,
                      controller: bimo,
                      mood: hitAge < 1
                          ? MascotMood.sad
                          : recentHit
                          ? MascotMood.happy
                          : MascotMood.idle,
                    ),
                  ),
                  if (hitAge < 0.35)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: ColoredBox(color: _danger.withValues(alpha: 0.28 * (1 - hitAge / 0.35))),
                      ),
                    ),
                  Positioned(left: 12, right: 12, top: 10, child: _Hud(game: game)),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Deep-space gradient with stars that drift down slowly and twinkle.
class _SpacePainter extends CustomPainter {
  _SpacePainter(this.time);

  final double time;
  static final _stars = List.generate(70, (i) {
    final r = Random(i * 7 + 3);
    return (r.nextDouble(), r.nextDouble(), 0.6 + r.nextDouble() * 1.6, r.nextDouble() * 6, 0.5 + r.nextDouble() * 2);
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [_space1, _space2],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(rect),
    );
    // A faint planet glow in a corner.
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.12),
      size.width * 0.28,
      Paint()
        ..shader = RadialGradient(colors: [const Color(0xFF8B5CF6).withValues(alpha: 0.35), Colors.transparent])
            .createShader(
              Rect.fromCircle(center: Offset(size.width * 0.85, size.height * 0.12), radius: size.width * 0.28),
            ),
    );
    final paint = Paint();
    for (final (x, y0, r, phase, speed) in _stars) {
      final y = (y0 + time * 0.012 * speed) % 1;
      paint.color = Colors.white.withValues(alpha: 0.25 + 0.75 * sin(time * speed + phase).abs());
      canvas.drawCircle(Offset(x * size.width, y * size.height), r, paint);
    }
  }

  @override
  bool shouldRepaint(_SpacePainter old) => old.time != time;
}

/// Lasers, explosions and landing shockwaves.
class _FxPainter extends CustomPainter {
  _FxPainter(this.game, {required this.groundY, required this.from});

  final DefenderGame game;
  final double groundY;
  final Offset from;

  @override
  void paint(Canvas canvas, Size size) {
    final t = game.time;
    for (final b in game.blasts) {
      final age = t - b.born;
      final at = Offset(b.x * size.width, b.y * groundY);
      switch (b.kind) {
        case BlastKind.hit:
          if (age < 0.22) {
            final k = 1 - age / 0.22;
            canvas.drawLine(
              from,
              at,
              Paint()
                ..color = _laser.withValues(alpha: k)
                ..strokeWidth = 10 * k
                ..strokeCap = StrokeCap.round
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
            );
            canvas.drawLine(
              from,
              at,
              Paint()
                ..color = Colors.white.withValues(alpha: k)
                ..strokeWidth = 3 * k
                ..strokeCap = StrokeCap.round,
            );
          }
          if (age < 0.7) {
            final k = age / 0.7;
            final fade = 1 - k;
            canvas.drawCircle(
              at,
              14 + 70 * Curves.easeOut.transform(k),
              Paint()
                ..color = _gold.withValues(alpha: 0.8 * fade)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 4 * fade + 1,
            );
            canvas.drawCircle(at, 26 * (1 - k), Paint()..color = Colors.white.withValues(alpha: 0.9 * fade));
            final dots = Paint();
            for (var i = 0; i < 16; i++) {
              final a = i / 16 * 2 * pi + b.born;
              final d = (50 + (i % 3) * 18) * Curves.easeOut.transform(k);
              dots.color = [_gold, _fire, Colors.white, _laser][i % 4].withValues(alpha: fade);
              canvas.drawCircle(at + Offset(cos(a), sin(a)) * d, 4.5 * fade + 1, dots);
            }
          }
        case BlastKind.ground:
          if (age < 0.8) {
            final k = age / 0.8;
            final fade = 1 - k;
            canvas.drawOval(
              Rect.fromCenter(center: Offset(at.dx, groundY), width: 30 + 200 * k, height: 10 + 40 * k),
              Paint()
                ..color = _danger.withValues(alpha: 0.85 * fade)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 5 * fade + 1,
            );
            final dots = Paint();
            for (var i = 0; i < 10; i++) {
              final a = pi + i / 9 * pi; // upwards
              final d = 60 * Curves.easeOut.transform(k);
              dots.color = [_fire, _danger, _gold][i % 3].withValues(alpha: fade);
              canvas.drawCircle(Offset(at.dx, groundY) + Offset(cos(a), sin(a)) * d, 4 * fade + 1, dots);
            }
          }
        case BlastKind.levelUp:
          break;
      }
    }
  }

  @override
  bool shouldRepaint(_FxPainter old) => true;
}

class _Ground extends StatelessWidget {
  const _Ground({required this.hit});

  final bool hit;

  @override
  Widget build(BuildContext context) {
    final color = hit ? _danger : _laser;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withValues(alpha: 0.30), const Color(0xFF020617)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border(top: BorderSide(color: color, width: 3)),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 18, spreadRadius: 1)],
      ),
    );
  }
}

/// A burning meteor with its letter, and the handshape when hints are on.
class _MeteorView extends StatelessWidget {
  const _MeteorView({required this.letter, required this.sign, required this.danger, required this.wobble});

  static const size = 66.0;

  final String letter;
  final Sign? sign;

  /// Close to the ground: glows red.
  final bool danger;
  final double wobble;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // Fire trail above the meteor.
          Positioned(
            bottom: size * 0.55,
            child: Container(
              width: size * 0.5,
              height: size * 1.1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    _fire.withValues(alpha: 0.35),
                    const Color(0xFFFDE68A).withValues(alpha: 0.8),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(size),
              ),
            ),
          ),
          Transform.rotate(
            angle: wobble,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: danger
                      ? const [Color(0xFFFECACA), _danger, Color(0xFF7F1D1D)]
                      : const [Color(0xFFFDE68A), _fire, Color(0xFF9A3412)],
                  center: const Alignment(-0.3, -0.3),
                ),
                boxShadow: [
                  BoxShadow(color: (danger ? _danger : _fire).withValues(alpha: 0.7), blurRadius: danger ? 22 : 14),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                letter,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                ),
              ),
            ),
          ),
          if (sign != null)
            Positioned(
              right: -14,
              bottom: -10,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
                ),
                clipBehavior: Clip.antiAlias,
                child: SignImage(sign!, fit: BoxFit.cover, decodeWidth: 38),
              ),
            ),
        ],
      ),
    );
  }
}

/// "+25" (and "Combo x3!") rising from an explosion.
class _Popup extends StatelessWidget {
  const _Popup({required this.blast, required this.age, required this.size, required this.groundY});

  final Blast blast;
  final double age;
  final Size size;
  final double groundY;

  @override
  Widget build(BuildContext context) {
    final fade = (1 - age / 0.9).clamp(0.0, 1.0);
    return Positioned(
      left: blast.x * size.width - 60,
      top: blast.y * groundY - 40 - 50 * age,
      width: 120,
      child: IgnorePointer(
        child: Opacity(
          opacity: fade,
          child: Column(
            children: [
              Text(
                '+${blast.points}',
                style: const TextStyle(
                  color: _gold,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                ),
              ),
              if (blast.combo >= 2)
                Text(
                  '🔥 Combo x${blast.combo}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelUp extends StatelessWidget {
  const _LevelUp({required this.level, required this.age});

  final int level;
  final double age;

  @override
  Widget build(BuildContext context) {
    final scale = Curves.elasticOut.transform((age / 0.6).clamp(0.0, 1.0));
    final fade = age < 1.1 ? 1.0 : (1 - (age - 1.1) / 0.4).clamp(0.0, 1.0);
    return Center(
      child: IgnorePointer(
        child: Opacity(
          opacity: fade,
          child: Transform.scale(
            scale: scale,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)]),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [BoxShadow(color: const Color(0xFFEC4899).withValues(alpha: 0.6), blurRadius: 20)],
              ),
              child: Text(
                'LEVEL $level  ⚡ Faster!',
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({required this.game});

  final DefenderGame game;

  @override
  Widget build(BuildContext context) {
    Widget pill(Widget child) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: child,
    );
    const text = TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14);
    return Row(
      children: [
        pill(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                AnimatedScale(
                  scale: i < game.lives ? 1 : 0.75,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  child: Text(i < game.lives ? '❤️' : '🖤', style: const TextStyle(fontSize: 15)),
                ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        pill(Text('⚡ Lv ${game.level}', style: text)),
        const Spacer(),
        pill(Text('⭐ ${game.score}', style: text.copyWith(color: _gold))),
      ],
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.35),
      child: Center(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(value),
          tween: Tween(begin: 2, end: 1),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutBack,
          builder: (context, s, child) => Transform.scale(scale: s, child: child),
          child: Text(
            '$value',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 96,
              fontWeight: FontWeight.w900,
              shadows: [Shadow(color: _laser, blurRadius: 30)],
            ),
          ),
        ),
      ),
    );
  }
}

/// The letter the camera sees right now, over the camera view.
class _SeenLetter extends StatelessWidget {
  const _SeenLetter();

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
                color: _laser,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [BoxShadow(color: _laser.withValues(alpha: 0.6), blurRadius: 12)],
              ),
              child: Text(
                '✋ $label',
                style: const TextStyle(color: Color(0xFF083344), fontSize: 20, fontWeight: FontWeight.w900),
              ),
            ),
    );
  }
}

// ---- Intro & results bits ----------------------------------------------------

class _IntroHero extends StatefulWidget {
  const _IntroHero({required this.sample});

  final Sign? sample;

  @override
  State<_IntroHero> createState() => _IntroHeroState();
}

class _IntroHeroState extends State<_IntroHero> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_anim.isAnimating) _anim.repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        height: 220,
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final t = _anim.value;
            // Two letters falling forever, one behind the other.
            Widget falling(String letter, double x, double offset) {
              final y = (t + offset) % 1;
              return Positioned(
                left: x,
                top: -70 + y * 200,
                child: Opacity(
                  opacity: y < 0.8 ? 1 : (1 - y) / 0.2,
                  child: _MeteorView(letter: letter, sign: null, danger: y > 0.65, wobble: sin(t * 6 + offset) * 0.1),
                ),
              );
            }

            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _SpacePainter(t * 4)),
                falling('B', 30, 0),
                falling('A', 230, 0.5),
                const Positioned(left: 0, right: 0, bottom: 0, height: 30, child: _Ground(hit: false)),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 22,
                  child: Center(child: Mascot(size: 90, mood: MascotMood.happy)),
                ),
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 16,
                  child: Text(
                    'Sign Defender',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      shadows: [Shadow(color: _laser, blurRadius: 16)],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.emoji, required this.label, required this.value});

  final String emoji;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: _space2.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _space2.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
