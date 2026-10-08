import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../cubits/recognition_cubit.dart';
import '../models/sign.dart';
import '../services/coop_sprint_game.dart';
import '../services/duel_service.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/duel_widgets.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_image.dart';
import '../widgets/user_avatar.dart';
import 'duel_result_screen.dart';

/// A player's turn in a Co-op Duel: one minute of signing to the camera.
/// Shows what the teammate already made, so they know how many are needed;
/// saves the count, then shows the team result.
class CoopPlayScreen extends StatefulWidget {
  const CoopPlayScreen({super.key, required this.duel});

  final Duel duel;

  @override
  State<CoopPlayScreen> createState() => _CoopPlayScreenState();
}

enum _Phase { loading, ready, countdown, playing, saving, failed }

class _CoopPlayScreenState extends State<CoopPlayScreen> with SingleTickerProviderStateMixin {
  late final _camera = RecognitionCubit(mode: widget.duel.mode);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  late Duel _duel = widget.duel;
  Map<String, Sign> _signs = {};
  _Phase _phase = _Phase.loading;
  CoopSprint? _game;
  int _countdown = 3;
  bool _hint = false;

  DuelPlayer? get _partner => _duel.opponent;

  int get _partnerSigns => _partner?.finished ?? false ? _partner!.score ?? 0 : 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await SignRepository.instance.all();
    // The teammate may have played since the list of duels was loaded.
    try {
      _duel = await DuelService.fetch(widget.duel.id);
    } catch (_) {}
    if (!mounted) return;
    _signs = {for (final s in all) s.key: s};
    for (final key in _duel.coopSigns.toSet()) {
      final s = _signs[key];
      if (s != null && s.hasImage) precacheImage(s.imageProvider, context);
    }
    setState(() => _phase = _Phase.ready);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _game?.dispose();
    _camera.close();
    super.dispose();
  }

  Future<void> _start() async {
    final game = CoopSprint(
      labels: [for (final key in _duel.coopSigns) _signs[key]?.label ?? key.split(':').last],
      partnerSigns: _partnerSigns,
    );
    setState(() {
      _game = game;
      _phase = _Phase.countdown;
      _countdown = 3;
    });
    await _camera.start();
    await _camera.setMode(_duel.mode);
    _camera.reset();
    if (!mounted) return;
    if (!(_camera.state.permission?.isGranted ?? false)) {
      setState(() => _phase = _Phase.ready);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Co-op needs the camera. Allow camera access, then try again.')));
      return;
    }
    // 3, 2, 1 while the camera warms up.
    for (var i = 3; i > 0; i--) {
      if (!mounted) return;
      setState(() => _countdown = i);
      await Future<void>.delayed(const Duration(milliseconds: 800));
    }
    if (!mounted) return;
    setState(() => _phase = _Phase.playing);
    _lastTick = Duration.zero;
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final game = _game;
    if (game == null) return;
    // At most 50 ms per step, so a hiccup doesn't eat seconds.
    final dt = min(0.05, (elapsed - _lastTick).inMicroseconds / 1e6);
    _lastTick = elapsed;
    game.update(dt);
    if (game.over) _finish();
  }

  void _onSign(String? label) {
    if (_phase != _Phase.playing) return;
    if (_game?.sign(label) ?? false) {
      Sfx.play(Sound.correct);
      setState(() => _hint = false);
    }
  }

  void _skip() {
    _game?.skip();
    setState(() => _hint = false);
  }

  Future<void> _finish() async {
    _ticker.stop();
    final game = _game!;
    setState(() => _phase = _Phase.saving);
    try {
      await DuelService.submitGame(
        _duel.id,
        score: game.signed,
        timeMs: (CoopSprint.seconds * 1000 - game.timeLeft * 1000).round(),
        stats: {'skips': game.skips},
      );
      UserData.instance.recordCoop(signs: game.signed);
      Sfx.play(Sound.complete);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DuelResultScreen(duelId: _duel.id)));
    } catch (_) {
      if (mounted) setState(() => _phase = _Phase.failed);
    }
  }

  /// Leaving early saves what was made so far, so the turn can't be replayed.
  Future<void> _leave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop your turn?'),
        content: const Text('Your signs so far will count for the team, and you can\'t play this turn again.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep signing')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Stop')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _ticker.stop();
    _game?.timeLeft = 0;
    await _finish();
  }

  @override
  Widget build(BuildContext context) {
    final playing = _phase == _Phase.countdown || _phase == _Phase.playing;
    return PopScope(
      canPop: !playing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _camera),
          BlocProvider.value(value: _camera.frames),
        ],
        child: BlocListener<RecognitionCubit, RecognitionState>(
          listenWhen: (p, c) => p.stableLabel != c.stableLabel,
          listener: (context, state) => _onSign(state.stableLabel),
          child: Scaffold(
            appBar: AppBar(title: const Text('🤝 Co-op Duel')),
            body: SafeArea(
              child: switch (_phase) {
                _Phase.loading || _Phase.saving => const Center(child: CircularProgressIndicator()),
                _Phase.ready => _ready(context),
                _Phase.failed => _failed(context),
                _ => ListenableBuilder(listenable: _game!, builder: (context, _) => _play(context)),
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Before the turn: the team goal, and what the teammate did.
  Widget _ready(BuildContext context) {
    final theme = Theme.of(context);
    final partner = _partner;
    final played = partner?.finished ?? false;
    final needed = max(0, CoopSprint.goal - _partnerSigns);
    final (headline, tip) = switch (partner) {
      null => ('You go first!', 'Sign as many as you can, then send the code to your teammate.'),
      _ when played => (
        '${partner.name} signed $_partnerSigns!',
        needed == 0
            ? 'The goal is already reached — add more for the team!'
            : 'You need $needed more to reach the goal.',
      ),
      _ => ('You go first!', '${partner.name} will add their signs after you.'),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          decoration: BoxDecoration(gradient: coopGradient, borderRadius: BorderRadius.circular(28)),
          child: Column(
            children: [
              const Text(
                'Team goal',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
              ),
              Text(
                '${CoopSprint.goal} signs',
                style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900),
              ),
              Text(
                '${CoopSprint.seconds.round()} seconds each · ${_duel.mode.title.toLowerCase()}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Mascot(size: 80, mood: MascotMood.happy),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '+',
                      style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900),
                    ),
                  ),
                  // Bima, Bimo's twin, on the same side this time.
                  const Mascot(size: 80, character: MascotCharacter.bima, mood: MascotMood.happy),
                ],
              ),
              const SizedBox(height: 12),
              TeamProgressBar(partner: _partnerSigns, mine: 0, goal: CoopSprint.goal),
              const SizedBox(height: 6),
              Text(
                '$_partnerSigns / ${CoopSprint.goal}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (partner != null) ...[
              UserAvatar(name: partner.name, url: partner.avatarUrl, size: 44),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(headline, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                  Text(tip, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (final (emoji, text) in const [
          ('👀', 'A sign appears — make it to the camera'),
          ('💡', 'Stuck? Peek at the picture, or skip'),
          ('⏱', 'Your turn ends after one minute'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        GlowButton(
          label: 'Start my turn',
          icon: Icons.videocam_rounded,
          colors: const [coopBlue, coopTeal],
          onPressed: _start,
        ),
      ],
    );
  }

  Widget _play(BuildContext context) {
    final game = _game!;
    final sign = _signs[_duel.coopSigns[game.index % _duel.coopSigns.length]];
    final secs = game.timeLeft.ceil();
    final popping = game.lastSignedAt != null && game.time - game.lastSignedAt! < 0.6;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        children: [
          // Team progress on top, like a shared scoreboard.
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(gradient: coopGradient, borderRadius: BorderRadius.circular(20)),
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      '⏱ ${secs}s',
                      style: TextStyle(
                        color: secs <= 10 ? const Color(0xFFFEF08A) : Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Spacer(),
                    AnimatedScale(
                      scale: popping ? 1.25 : 1,
                      duration: const Duration(milliseconds: 150),
                      child: Text(
                        'You: ${game.signed}',
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Team ${game.teamTotal}/${CoopSprint.goal}',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TeamProgressBar(partner: game.partnerSigns, mine: game.signed, goal: CoopSprint.goal),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SIGN THIS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                      child: Text(
                        game.current,
                        key: ValueKey(game.index),
                        style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900, color: coopBlue, height: 1),
                      ),
                    ),
                  ],
                ),
              ),
              if (_hint && sign != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SignImage(sign, width: 72, height: 72, fit: BoxFit.cover, decodeWidth: 72),
                )
              else
                TextButton.icon(
                  icon: const Icon(Icons.lightbulb_outline),
                  label: const Text('Hint'),
                  onPressed: _phase == _Phase.playing ? () => setState(() => _hint = true) : null,
                ),
              const SizedBox(width: 6),
              OutlinedButton(onPressed: _phase == _Phase.playing ? _skip : null, child: const Text('Skip')),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                const RecognitionCamera(),
                if (_phase == _Phase.countdown)
                  ColoredBox(
                    color: Colors.black45,
                    child: Center(
                      child: Text(
                        '$_countdown',
                        style: const TextStyle(color: Colors.white, fontSize: 96, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                if (popping)
                  const Center(
                    child: Text(
                      '+1',
                      style: TextStyle(
                        color: Color(0xFF22C55E),
                        fontSize: 72,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: Colors.black38, blurRadius: 12)],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (game.needed > 0 && game.partnerSigns > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${game.needed} more for the goal!',
                style: const TextStyle(fontWeight: FontWeight.w900, color: coopTeal),
              ),
            ),
        ],
      ),
    );
  }

  Widget _failed(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Mascot(size: 100, mood: MascotMood.oops),
            const SizedBox(height: 12),
            const Text('Couldn\'t save your turn.\nCheck your internet connection.', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _finish, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
