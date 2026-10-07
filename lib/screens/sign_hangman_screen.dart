import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../cubits/recognition_cubit.dart';
import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/hangman_game.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/speed_run_words.dart';
import '../services/user_data.dart';
import '../widgets/confetti.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

const _sky1 = Color(0xFF38BDF8);
const _sky2 = Color(0xFFA78BFA);
const _right = Color(0xFF22C55E);
const _wrong = Color(0xFFEF4444);

/// Bright balloon colours, one per balloon.
const _balloonColors = [
  Color(0xFFF43F5E),
  Color(0xFFF59E0B),
  Color(0xFFFACC15),
  Color(0xFF22C55E),
  Color(0xFF0EA5E9),
  Color(0xFFEC4899),
];

/// Hangman with fingerspelling: guess the word letter by letter by signing
/// to the camera. Each wrong letter pops one of Bimo's balloons.
class SignHangmanScreen extends StatefulWidget {
  const SignHangmanScreen({super.key, this.random});

  /// For tests: picks the same words every time.
  final Random? random;

  @override
  State<SignHangmanScreen> createState() => _SignHangmanScreenState();
}

enum _Phase { loading, intro, playing, over }

class _SignHangmanScreenState extends State<SignHangmanScreen> {
  final _camera = RecognitionCubit(mode: SignMode.alphabet);
  final _bimo = MascotController();
  late final _random = widget.random ?? Random();

  Map<String, Sign> _letters = {};
  List<SpeedRunWord> _words = [];
  _Phase _phase = _Phase.loading;
  HangmanGame? _game;
  bool _cameraStarted = false;
  bool _newBest = false;

  /// Feedback for the last letter, e.g. "No B" (null = none yet).
  (String, Color)? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final (signs, words) = (await SignRepository.instance.all(), await SpeedRunWords.instance.all());
    // J and Z are signed with a movement the handshape model can't follow.
    final letters = {
      for (final s in signs)
        if (s.mode == SignMode.alphabet && s.recognizable && s.label.length == 1 && !'JZ'.contains(s.label)) s.label: s,
    };
    if (!mounted) return;
    setState(() {
      _letters = letters;
      _words = words;
      _phase = _Phase.intro;
    });
  }

  @override
  void dispose() {
    _game?.dispose();
    _camera.close();
    super.dispose();
  }

  // ---- Game flow -------------------------------------------------------------

  Future<void> _start() async {
    final round = HangmanGame.pickRound(_words, _letters.keys.toSet(), _random);
    if (round.isEmpty) return;
    if (!_cameraStarted || !(_camera.state.permission?.isGranted ?? false)) {
      await _camera.start();
      _cameraStarted = true;
    } else {
      _camera.reset();
    }
    if (!mounted) return;
    if (!(_camera.state.permission?.isGranted ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign Hangman needs the camera. Allow camera access, then try again.')),
      );
      return;
    }
    _game?.dispose();
    setState(() {
      _game = HangmanGame(words: round);
      _newBest = false;
      _message = null;
      _phase = _Phase.playing;
    });
  }

  void _onSign(String? label) {
    final game = _game;
    if (_phase != _Phase.playing || game == null) return;
    final guess = game.sign(label);
    if (guess == null) return;
    setState(() {
      _message = switch (guess) {
        Guess.right => ('✓ $label is in the word', _right),
        Guess.wrong => ('✗ No $label — a balloon popped!', _wrong),
        Guess.repeat => ('You already tried $label', const Color(0xFF4C1D95)),
      };
    });
    if (guess == Guess.repeat) return;
    if (game.wordOver) {
      _onWordOver();
    } else {
      Sfx.play(guess == Guess.right ? Sound.correct : Sound.wrong);
    }
  }

  void _onWordOver() {
    final game = _game!;
    if (game.solved) {
      Sfx.play(Sound.complete);
      _bimo.celebrate();
    } else {
      Sfx.play(Sound.wrong);
    }
    setState(() => _message = null);
  }

  void _giveUp() {
    _game?.giveUp();
    _onWordOver();
  }

  void _next() {
    final game = _game!;
    if (!game.isLastWord) {
      game.next();
      _camera.reset();
      setState(() => _message = null);
      return;
    }
    final best = UserData.instance.recordHangman(score: game.score, solved: game.solvedCount);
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
          appBar: AppBar(title: const Text('🎈 Sign Hangman')),
          body: SafeArea(
            child: switch (_phase) {
              _Phase.loading => const Center(child: CircularProgressIndicator()),
              _Phase.intro => _intro(context),
              _Phase.playing => _play(context),
              _Phase.over => _results(context),
            },
          ),
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final theme = Theme.of(context);
    final best = UserData.instance.hangmanBestScore;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          height: 230,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_sky1, _sky2],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          child: const _BalloonScene(left: HangmanGame.balloons, mood: MascotMood.happy),
        ),
        const SizedBox(height: 16),
        for (final (emoji, text) in [
          ('🔤', 'Guess the hidden Malay word, letter by letter'),
          ('✋', 'Fingerspell a letter to the camera to guess it'),
          ('🎈', 'Each wrong letter pops one of Bimo\'s ${HangmanGame.balloons} balloons'),
          ('💡', 'The clue tells you what the word means'),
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
          colors: const [Color(0xFF0EA5E9), Color(0xFF8B5CF6)],
          label: 'Start',
          icon: Icons.play_arrow_rounded,
          onPressed: _letters.isEmpty || _words.isEmpty ? null : _start,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '${HangmanGame.roundSize} words a round. No timer — take your time.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _play(BuildContext context) {
    final game = _game!;
    return ListenableBuilder(
      listenable: game,
      builder: (context, _) => Column(
        children: [
          Expanded(
            flex: 12,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [_sky1, _sky2],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: game.wordOver ? _wordOver(game) : _guessing(game),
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
      ),
    );
  }

  Widget _guessing(HangmanGame game) {
    final wrong = game.wrong;
    return Column(
      children: [
        _Hud(game: game, onGiveUp: _giveUp),
        Expanded(
          child: _BalloonScene(
            left: game.balloonsLeft,
            mood: game.balloonsLeft <= 2 ? MascotMood.sad : MascotMood.idle,
            bimo: _bimo,
          ),
        ),
        Text(
          'Clue: ${game.current.meaning ?? 'a Malay word'}',
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: _WordTiles(letters: game.revealed),
        ),
        SizedBox(
          height: 34,
          child: Center(
            child: _message == null
                ? (wrong.isEmpty
                      ? Text('Sign a letter to guess', style: TextStyle(color: Colors.white.withValues(alpha: 0.85)))
                      : Text(
                          'Not in the word: ${wrong.join(' ')}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ))
                : Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      _message!.$1,
                      style: TextStyle(color: _message!.$2, fontSize: 15, fontWeight: FontWeight.w900),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  /// The answer, fingerspelled as pictures, and a button to go on.
  Widget _wordOver(HangmanGame game) {
    final solved = game.solved;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Center(
              child: Mascot(size: 84, controller: _bimo, mood: solved ? MascotMood.happy : MascotMood.sad),
            ),
            Text(
              solved
                  ? 'Betul! +${game.wordPoints} points'
                  : game.balloonsLeft > 0
                  ? 'The word was…'
                  : 'Oh no, the balloons are gone!',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              '${game.word}${game.current.meaning == null ? '' : ' — ${game.current.meaning}'}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final l in game.word.split(''))
                  Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _letters[l] == null
                            ? const SizedBox(width: 52, height: 52)
                            : SignImage(_letters[l]!, width: 52, height: 52, fit: BoxFit.cover, decodeWidth: 52),
                      ),
                      Text(
                        l,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF0F172A),
                minimumSize: const Size.fromHeight(46),
              ),
              icon: Icon(game.isLastWord ? Icons.emoji_events_rounded : Icons.arrow_forward_rounded),
              label: Text(game.isLastWord ? 'See results' : 'Next word'),
              onPressed: _next,
            ),
          ],
        ),
        if (solved) const Positioned.fill(child: IgnorePointer(child: Confetti(pieces: 30))),
      ],
    );
  }

  Widget _results(BuildContext context) {
    final game = _game!;
    final good = game.solvedCount >= 4;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_sky1, _sky2],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  Mascot(
                    size: 110,
                    mood: game.solvedCount == 0 ? MascotMood.sad : MascotMood.happy,
                    celebrateOnStart: good,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    game.solvedCount == game.words.length
                        ? 'Perfect! Every word guessed 🎉'
                        : good
                        ? 'Hebat! Great guessing!'
                        : game.solvedCount == 0
                        ? 'Tricky words! Try again'
                        : 'Nice — keep practising!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${game.score}',
                    style: const TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    'points · ${game.solvedCount} of ${game.words.length} words',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
                  ),
                ],
              ),
            ),
            XpChip(UserData.hangmanXp(game.solvedCount)),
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
            for (var i = 0; i < game.words.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(game.words[i].word, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
                subtitle: game.words[i].meaning == null ? null : Text(game.words[i].meaning!),
                trailing: Icon(
                  game.results[i] ? Icons.check_circle : Icons.cancel,
                  color: game.results[i] ? _right : _wrong,
                ),
              ),
            const SizedBox(height: 12),
            GlowButton(
              colors: const [Color(0xFF0EA5E9), Color(0xFF8B5CF6)],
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

/// Word number, balloons left, score and a way out of a word.
class _Hud extends StatelessWidget {
  const _Hud({required this.game, required this.onGiveUp});

  final HangmanGame game;
  final VoidCallback onGiveUp;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 0),
      child: Row(
        children: [
          Text('Word ${game.index + 1} / ${game.words.length}', style: style),
          const SizedBox(width: 14),
          Text('🎈 ${game.balloonsLeft}', style: style),
          const SizedBox(width: 14),
          Text('⭐ ${game.score}', style: style),
          const Spacer(),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white, visualDensity: VisualDensity.compact),
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: const Text('Give up'),
            onPressed: onGiveUp,
          ),
        ],
      ),
    );
  }
}

/// One tile per letter: blank until guessed.
class _WordTiles extends StatelessWidget {
  const _WordTiles({required this.letters});

  final List<String?> letters;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final l in letters)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 38,
              height: 46,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: l == null ? Colors.white.withValues(alpha: 0.25) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text(
                l ?? '',
                style: const TextStyle(color: Color(0xFF4C1D95), fontSize: 24, fontWeight: FontWeight.w900),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bimo holding a bunch of balloons. When [left] goes down, the last balloon
/// bursts with a little pop.
class _BalloonScene extends StatefulWidget {
  const _BalloonScene({required this.left, required this.mood, this.bimo});

  final int left;
  final MascotMood mood;
  final MascotController? bimo;

  @override
  State<_BalloonScene> createState() => _BalloonSceneState();
}

class _BalloonSceneState extends State<_BalloonScene> with TickerProviderStateMixin {
  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late final _sway = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_sway.isAnimating) _sway.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_BalloonScene old) {
    super.didUpdateWidget(old);
    if (widget.left < old.left) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    _sway.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final bimoSize = min(84.0, box.maxHeight * 0.45);
        return AnimatedBuilder(
          animation: Listenable.merge([_pop, _sway]),
          builder: (context, _) => Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _BalloonPainter(
                    left: widget.left,
                    pop: _pop.isAnimating ? _pop.value : null,
                    sway: _sway.value * 2 - 1,
                    handY: box.maxHeight - bimoSize * 0.55,
                  ),
                ),
              ),
              Positioned(
                left: box.maxWidth / 2 - bimoSize / 2,
                bottom: 0,
                child: Mascot(size: bimoSize, mood: widget.mood, controller: widget.bimo),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Up to six balloons in an arc above Bimo's hand, strings meeting at the
/// hand. [pop] (0–1) draws the burst of the balloon that just popped.
class _BalloonPainter extends CustomPainter {
  _BalloonPainter({required this.left, required this.pop, required this.sway, required this.handY});

  final int left;
  final double? pop;
  final double sway;
  final double handY;

  @override
  void paint(Canvas canvas, Size size) {
    final hand = Offset(size.width / 2, handY);
    final r = min(22.0, size.height * 0.11);
    final top = r + 6;
    final span = min(size.width * 0.62, 6 * r * 2.1);
    Offset centre(int i) {
      // Two rows: three on top, three a little lower and in between.
      final row = i.isEven ? 0 : 1;
      final x = size.width / 2 - span / 2 + span * (i / 5);
      final y = top + row * r * 1.1 + (i == 2 || i == 3 ? -r * 0.3 : 0);
      return Offset(x + sway * (3 + i), y);
    }

    final string = Paint()
      ..color = Colors.white.withValues(alpha: 0.8)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < left; i++) {
      final c = centre(i);
      final path = Path()
        ..moveTo(c.dx, c.dy + r * 1.15)
        ..quadraticBezierTo((c.dx + hand.dx) / 2 + sway * 6, (c.dy + hand.dy) / 2, hand.dx, hand.dy);
      canvas.drawPath(path, string);
    }
    for (var i = 0; i < left; i++) {
      _balloon(canvas, centre(i), r, _balloonColors[i % _balloonColors.length]);
    }
    // The balloon that just popped is the next one after those still left.
    if (pop != null && left < 6) {
      final c = centre(left);
      final burst = Paint()
        ..color = _balloonColors[left % _balloonColors.length].withValues(alpha: 1 - pop!)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (var k = 0; k < 8; k++) {
        final a = k * pi / 4;
        final d1 = r * (0.4 + pop! * 0.8), d2 = r * (0.8 + pop! * 1.2);
        canvas.drawLine(c + Offset(cos(a) * d1, sin(a) * d1), c + Offset(cos(a) * d2, sin(a) * d2), burst);
      }
    }
  }

  void _balloon(Canvas canvas, Offset c, double r, Color color) {
    final body = Rect.fromCenter(center: c, width: r * 1.8, height: r * 2.2);
    canvas.drawOval(body, Paint()..color = color);
    // Shine and knot.
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(-r * 0.35, -r * 0.45), width: r * 0.45, height: r * 0.7),
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );
    final knot = Path()
      ..moveTo(c.dx - r * 0.18, c.dy + r * 1.22)
      ..lineTo(c.dx + r * 0.18, c.dy + r * 1.22)
      ..lineTo(c.dx, c.dy + r * 1.05)
      ..close();
    canvas.drawPath(knot, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BalloonPainter old) =>
      old.left != left || old.pop != pop || old.sway != sway || old.handY != handY;
}

/// The letter the camera currently sees.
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
              decoration: BoxDecoration(color: _sky2, borderRadius: BorderRadius.circular(999)),
              child: Text(
                '✋ $label',
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
              ),
            ),
    );
  }
}
