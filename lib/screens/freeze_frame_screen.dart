import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../cubits/recognition_cubit.dart';
import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/freeze_frame_game.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/confetti.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

const _cyan = Color(0xFF06B6D4);
const _blue = Color(0xFF2563EB);
const _night = Color(0xFF0F172A);
const _right = Color(0xFF22C55E);
const _wrong = Color(0xFFEF4444);

/// A sign's picture flashes, then hides: sign it back to the camera from
/// memory. The flash gets shorter every round; running out of time costs
/// one of three lives.
class FreezeFrameScreen extends StatefulWidget {
  const FreezeFrameScreen({super.key});

  @override
  State<FreezeFrameScreen> createState() => _FreezeFrameScreenState();
}

enum _Phase { loading, intro, countdown, playing, over }

class _FreezeFrameScreenState extends State<FreezeFrameScreen> with SingleTickerProviderStateMixin {
  final _camera = RecognitionCubit(mode: SignMode.alphabet);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  /// Recognisable signs per mode, by label.
  final _signs = <SignMode, Map<String, Sign>>{};
  SignMode _mode = SignMode.alphabet;
  _Phase _phase = _Phase.loading;
  FreezeFrameGame? _game;
  FramePhase? _lastGamePhase;
  int _countdown = 3;
  bool _cameraStarted = false;
  bool _newBest = false;

  Map<String, Sign> get _current => _signs[_mode] ?? const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await SignRepository.instance.all();
    for (final mode in [SignMode.alphabet, SignMode.number]) {
      // J and Z are signed with a movement the handshape model can't follow;
      // only signs with a photo can be flashed.
      _signs[mode] = {
        for (final s in all)
          if (s.mode == mode && s.recognizable && s.hasImage && !(mode == SignMode.alphabet && 'JZ'.contains(s.label)))
            s.label: s,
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
    _ticker.dispose();
    _game?.dispose();
    _camera.close();
    super.dispose();
  }

  // ---- Game flow -------------------------------------------------------------

  Future<void> _start() async {
    if (_current.length < 2) return;
    _game?.dispose();
    final game = FreezeFrameGame(labels: _current.keys.toList());
    setState(() {
      _game = game;
      _lastGamePhase = game.phase;
      _newBest = false;
      _countdown = 3;
      _phase = _Phase.countdown;
    });
    if (!_cameraStarted || !(_camera.state.permission?.isGranted ?? false)) {
      await _camera.start();
      _cameraStarted = true;
    }
    await _camera.setMode(_mode);
    _camera.reset();
    if (!mounted) return;
    if (!(_camera.state.permission?.isGranted ?? false)) {
      setState(() => _phase = _Phase.intro);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Freeze Frame needs the camera. Allow camera access, then try again.')),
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
    // At most 50 ms per step, so a hiccup doesn't skip a whole flash.
    final dt = min(0.05, (elapsed - _lastTick).inMicroseconds / 1e6);
    _lastTick = elapsed;
    game.update(dt);
    if (game.phase != _lastGamePhase) {
      _lastGamePhase = game.phase;
      switch (game.phase) {
        case FramePhase.right:
          Sfx.play(Sound.correct);
        case FramePhase.missed:
          Sfx.play(Sound.wrong);
        case FramePhase.recall || FramePhase.flash:
          break;
      }
    }
    if (game.over) _gameOver();
  }

  void _onSign(String? label) {
    if (_phase == _Phase.playing) _game?.sign(label);
  }

  void _gameOver() {
    _ticker.stop();
    final game = _game!;
    final best = UserData.instance.recordFreezeFrame(score: game.score, signed: game.signed);
    Timer(const Duration(milliseconds: 400), () {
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
          appBar: AppBar(title: const Text('📸 Freeze Frame')),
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
    final best = UserData.instance.freezeFrameBestScore;
    final sample = _signs[SignMode.alphabet]?['B'];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_night, _blue],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _FrameCard(
                size: 80,
                child: sample == null ? null : SignImage(sample, fit: BoxFit.cover, decodeWidth: 80),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 30),
              ),
              const _FrameCard(size: 80),
              const SizedBox(width: 8),
              const Mascot(size: 60, mood: MascotMood.happy),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final (emoji, text) in [
          ('📸', 'A sign flashes for a moment, then hides'),
          ('✋', 'Sign it back to the camera from memory'),
          ('⏱', 'You have ${FreezeFrameGame.recallSeconds.round()} seconds — the flash gets shorter every round'),
          ('❤️', 'Running out of time costs one of 3 lives'),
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
        Row(
          children: [
            for (final (mode, emoji, label) in const [
              (SignMode.alphabet, '🔤', 'Letters'),
              (SignMode.number, '🔢', 'Numbers'),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: SizedBox(
                      width: double.infinity,
                      child: Text('$emoji  $label', textAlign: TextAlign.center),
                    ),
                    selected: _mode == mode,
                    showCheckmark: false,
                    selectedColor: _cyan,
                    onSelected: (_) => setState(() => _mode = mode),
                  ),
                ),
              ),
          ],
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
          colors: const [_cyan, _blue],
          label: 'Start',
          icon: Icons.camera_alt_rounded,
          onPressed: _current.length < 2 ? null : _start,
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
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_night, _blue],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: _phase == _Phase.countdown
                    ? Center(
                        child: Text(
                          '$_countdown',
                          style: const TextStyle(color: Colors.white, fontSize: 96, fontWeight: FontWeight.w900),
                        ),
                      )
                    : ListenableBuilder(listenable: game, builder: (context, _) => _stage(game)),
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
                const Positioned(top: 10, right: 10, child: _SeenSign()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Round, lives and score; the flashed / hidden / answered sign; a timer bar.
  Widget _stage(FreezeFrameGame game) {
    final sign = _current[game.target];
    const label = TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14);
    final (String title, Color barColor) = switch (game.phase) {
      FramePhase.flash => ('Remember it!', _cyan),
      FramePhase.recall => ('Now sign it!', Colors.amber),
      FramePhase.right => ('✓ ${game.target}  +${game.lastPoints}', _right),
      FramePhase.missed => ('It was ${game.target}', _wrong),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      child: Column(
        children: [
          Row(
            children: [
              Text('Round ${game.round}', style: label),
              const Spacer(),
              for (var i = 0; i < 3; i++)
                Icon(Icons.favorite_rounded, size: 18, color: i < game.lives ? _wrong : Colors.white24),
              const SizedBox(width: 12),
              Text('⭐ ${game.score}', style: label),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: _FrameCard(
                border: switch (game.phase) {
                  FramePhase.right => _right,
                  FramePhase.missed => _wrong,
                  _ => null,
                },
                child: game.phase == FramePhase.recall || sign == null
                    ? null
                    : SignImage(sign, key: ValueKey('${game.round}:${game.phase}'), fit: BoxFit.cover),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              color: game.phase == FramePhase.right || game.phase == FramePhase.missed ? barColor : Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              // Counts down.
              value: 1 - game.progress,
              minHeight: 8,
              color: barColor,
              backgroundColor: Colors.white12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _results(BuildContext context) {
    final game = _game!;
    final good = game.signed >= 10;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_night, _blue],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  Mascot(size: 110, mood: game.signed == 0 ? MascotMood.sad : MascotMood.happy, celebrateOnStart: good),
                  const SizedBox(height: 6),
                  Text(
                    game.signed == 0
                        ? 'Those were quick! Try again'
                        : good
                        ? 'Hebat! What a memory! 📸'
                        : 'Nice — keep practising!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    '${game.score}',
                    style: const TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    'points · ${game.signed} signed · reached round ${game.round}',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                  ),
                ],
              ),
            ),
            XpChip(UserData.freezeFrameXp(game.signed)),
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
            const SizedBox(height: 20),
            GlowButton(
              colors: const [_cyan, _blue],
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
        if (good) const Positioned.fill(child: IgnorePointer(child: Confetti(pieces: 50))),
      ],
    );
  }
}

/// A photo frame: the sign, or a "?" while it's hidden.
class _FrameCard extends StatelessWidget {
  const _FrameCard({this.child, this.border, this.size});

  final Widget? child;
  final Color? border;

  /// Fixed size, or null to fill the space given.
  final double? size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border ?? Colors.white38, width: border == null ? 2 : 4),
      ),
      clipBehavior: Clip.antiAlias,
      child:
          child ??
          const Center(
            child: Text(
              '?',
              style: TextStyle(color: Colors.white70, fontSize: 56, fontWeight: FontWeight.w900),
            ),
          ),
    );
  }
}

/// The sign the camera currently sees.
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
              decoration: BoxDecoration(color: _cyan, borderRadius: BorderRadius.circular(999)),
              child: Text(
                '✋ $label',
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
              ),
            ),
    );
  }
}
