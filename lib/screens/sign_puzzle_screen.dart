import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sfx.dart';
import '../services/sign_puzzle_game.dart';
import '../services/sign_repository.dart';
import '../services/speed_run_words.dart';
import '../services/user_data.dart';
import '../widgets/confetti.dart';
import '../widgets/game_kit.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

const _green = Color(0xFF22C55E);
const _yellow = Color(0xFFEAB308);
const _grey = Color(0xFF6B7280);

/// Wordle's green to yellow.
const _colors = [Color(0xFF16A34A), Color(0xFFCA8A04)];

Color _colorOf(LetterResult r) => switch (r) {
  LetterResult.correct => _green,
  LetterResult.present => _yellow,
  LetterResult.absent => _grey,
};

/// Guess a hidden five-letter word on a keyboard of fingerspelling signs;
/// tiles turn green, yellow or grey. A new random word every game.
class SignPuzzleScreen extends StatefulWidget {
  const SignPuzzleScreen({super.key, this.random});

  /// For tests: the same words every time.
  final Random? random;

  @override
  State<SignPuzzleScreen> createState() => _SignPuzzleScreenState();
}

enum _Phase { loading, intro, playing, over }

class _SignPuzzleScreenState extends State<SignPuzzleScreen> {
  static const _rows = ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'];

  late final _random = widget.random ?? Random();
  final _focus = FocusNode();

  _Phase _phase = _Phase.loading;
  SignPuzzle? _game;

  /// Fingerspelling sign per letter.
  Map<String, Sign> _letters = {};

  /// Hide the letters on the keys (and on tiles until they're marked).
  bool _signsOnly = false;

  /// Bumped to shake the current row ("not enough letters").
  int _shakes = 0;
  String? _toast;
  Timer? _toastTimer;
  Timer? _finishTimer;
  int _xp = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final alphabet = await SignRepository.instance.byMode(SignMode.alphabet);
    if (!mounted) return;
    setState(() {
      _letters = {for (final s in alphabet) s.label.toUpperCase(): s};
      _phase = _Phase.intro;
    });
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _finishTimer?.cancel();
    _focus.dispose();
    _game?.dispose();
    super.dispose();
  }

  void _start() {
    final last = _game?.answer;
    _game?.dispose();
    _finishTimer?.cancel();
    setState(() {
      _game = SignPuzzle(word: SignPuzzle.pickWord(_random, avoid: last));
      _toast = null;
      _phase = _Phase.playing;
    });
    _focus.requestFocus();
  }

  void _type(String letter) => _game?.type(letter);

  void _submit() {
    final game = _game;
    if (game == null || game.over) return;
    if (!game.submit()) {
      Sfx.play(Sound.wrong);
      setState(() => _shakes++);
      _say('Not enough letters');
      return;
    }
    if (!game.over) return;
    _xp = UserData.instance.recordPuzzle(won: game.won, guesses: game.guesses.length);
    if (!game.won) _say(game.answer);
    // Let the last row flip first.
    _finishTimer = Timer(Duration(milliseconds: SignPuzzle.length * _Tile.stagger + (game.won ? 900 : 1600)), () {
      if (!mounted || _game != game) return;
      Sfx.play(game.won ? Sound.complete : Sound.wrong);
      setState(() => _phase = _Phase.over);
    });
  }

  void _say(String text) {
    _toastTimer?.cancel();
    setState(() => _toast = text);
    _toastTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _phase != _Phase.playing) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter) {
      _submit();
    } else if (key == LogicalKeyboardKey.backspace) {
      _game?.backspace();
    } else if (event.character case final c? when RegExp(r'^[a-zA-Z]$').hasMatch(c)) {
      _type(c.toUpperCase());
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🟩 Sign Puzzle'),
        actions: [
          if (_phase == _Phase.playing)
            IconButton(
              tooltip: _signsOnly ? 'Show letters' : 'Signs only',
              icon: Icon(_signsOnly ? Icons.visibility_off_rounded : Icons.visibility_rounded),
              onPressed: () => setState(() => _signsOnly = !_signsOnly),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: switch (_phase) {
          _Phase.loading => const Center(child: CircularProgressIndicator()),
          _Phase.intro => _intro(context),
          _Phase.playing => Focus(
            focusNode: _focus,
            autofocus: true,
            onKeyEvent: _onKey,
            child: ListenableBuilder(listenable: _game!, builder: (context, _) => _play(context)),
          ),
          _Phase.over => _results(context),
        },
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final data = UserData.instance;
    const art = [
      LetterResult.correct,
      LetterResult.absent,
      LetterResult.present,
      LetterResult.absent,
      LetterResult.correct,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        GameHero(
          colors: _colors,
          title: 'Sign Puzzle',
          tagline: 'Find the hidden word, one fingerspelled guess at a time!',
          art: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (i, r) in art.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GameFloat(
                    phase: i * 1.2,
                    amplitude: 4,
                    child: Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _colorOf(r),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: Text(
                        'SIGN!'[i],
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const GameHowTo(
          color: Color(0xFF16A34A),
          steps: [
            ('🤟', 'Type a 5-letter word with the sign keys'),
            ('🟩', 'Green: right letter, right spot'),
            ('🟨', 'Yellow: in the word, wrong spot'),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: GameOptionTile(
                emoji: '🔤',
                label: 'Normal',
                detail: 'Signs and letters',
                colors: _colors,
                selected: !_signsOnly,
                onTap: () => setState(() => _signsOnly = false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GameOptionTile(
                emoji: '🧠',
                label: 'Signs only',
                detail: 'No letters on the keys',
                colors: _colors,
                selected: _signsOnly,
                onTap: () => setState(() => _signsOnly = true),
              ),
            ),
          ],
        ),
        if (data.puzzleBestStreak > 0)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '🏆 Best win streak: ${data.puzzleBestStreak}'
                  '${data.puzzleStreak > 0 ? ' · now 🔥 ${data.puzzleStreak}' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF854D0E)),
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        GlowButton(colors: _colors, label: 'Start', icon: Icons.play_arrow_rounded, onPressed: _start),
      ],
    );
  }

  Widget _play(BuildContext context) {
    final game = _game!;
    final keys = game.keyResults;
    final streak = UserData.instance.puzzleStreak;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Row(
            children: [
              HudPill.text(
                'Guess ${min(game.guesses.length + 1, SignPuzzle.maxGuesses)} / ${SignPuzzle.maxGuesses}',
                color: _colors.first,
              ),
              const Spacer(),
              if (streak > 0) HudPill.text('🔥 $streak', color: const Color(0xFFF97316)),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: _grid(game)),
              if (_toast != null)
                Positioned(
                  top: 8,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(12)),
                      child: Text(
                        _toast!,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Column(
            children: [
              for (final (r, row) in _rows.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      if (r == 1) const Spacer(),
                      if (r == 2)
                        Expanded(
                          flex: 3,
                          child: _ActionKey(key: const ValueKey('enter'), label: 'ENTER', onTap: _submit),
                        ),
                      for (final l in row.split(''))
                        Expanded(
                          flex: 2,
                          child: _Key(
                            key: ValueKey('key-$l'),
                            letter: l,
                            sign: _letters[l],
                            result: keys[l],
                            showLetter: !_signsOnly,
                            onTap: () => _type(l),
                          ),
                        ),
                      if (r == 2)
                        Expanded(
                          flex: 3,
                          child: _ActionKey(
                            key: const ValueKey('backspace'),
                            icon: Icons.backspace_outlined,
                            onTap: game.backspace,
                          ),
                        ),
                      if (r == 1) const Spacer(),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _grid(SignPuzzle game) {
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 6.0;
        final size = min(
          (box.maxWidth - 32 - gap * (SignPuzzle.length - 1)) / SignPuzzle.length,
          (box.maxHeight - 8 - gap * (SignPuzzle.maxGuesses - 1)) / SignPuzzle.maxGuesses,
        ).clamp(24.0, 68.0);
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var r = 0; r < SignPuzzle.maxGuesses; r++)
                Padding(
                  padding: EdgeInsets.only(top: r == 0 ? 0 : gap),
                  child: _row(game, r, size, gap),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(SignPuzzle game, int r, double size, double gap) {
    final guesses = game.guesses;
    final submitted = r < guesses.length;
    final current = r == guesses.length && !game.over;
    final text = submitted ? guesses[r] : (current ? game.current : '');
    final results = submitted ? SignPuzzle.score(text, game.answer) : null;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < SignPuzzle.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          _Tile(
            key: ValueKey('tile-$r-$i'),
            size: size,
            letter: i < text.length ? text[i] : null,
            sign: i < text.length ? _letters[text[i]] : null,
            result: results?[i],
            index: i,
            showLetter: !_signsOnly || results != null,
            won: submitted && game.won && r == guesses.length - 1,
          ),
        ],
      ],
    );
    return current ? _Shake(key: ValueKey('shake-$_shakes'), child: row) : row;
  }

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final game = _game!;
    final data = UserData.instance;
    final played = data.puzzlePlayed;
    final distribution = data.puzzleDistribution;
    final most = distribution.fold(1, max);
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Center(
              child: Mascot(size: 100, mood: game.won ? MascotMood.proud : MascotMood.oops, celebrateOnStart: game.won),
            ),
            const SizedBox(height: 4),
            Text(
              game.won
                  ? switch (game.guesses.length) {
                      1 => 'Luar biasa! First try! 🤯',
                      2 => 'Hebat! In just 2!',
                      3 => 'Bagus! Solved in 3',
                      _ => 'Phew — solved in ${game.guesses.length}!',
                    }
                  : 'So close! Try another word',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            _WordCard(word: game.word, letters: _letters),
            if (_xp > 0) XpChip(_xp),
            const SizedBox(height: 16),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: GameStat(emoji: '🎮', value: '$played', label: 'played'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GameStat(
                      emoji: '🎯',
                      value: played == 0 ? '–' : '${(data.puzzleWins * 100 / played).round()}%',
                      label: 'win rate',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GameStat(emoji: '🔥', value: '${data.puzzleStreak}', label: 'streak'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GameStat(emoji: '🏆', value: '${data.puzzleBestStreak}', label: 'best'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Guesses', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            for (var n = 1; n <= SignPuzzle.maxGuesses; n++)
              _DistributionBar(
                guesses: n,
                count: distribution[n - 1],
                fraction: distribution[n - 1] / most,
                current: game.won && game.guesses.length == n,
              ),
            const SizedBox(height: 16),
            GlowButton(colors: _colors, label: 'Play again', icon: Icons.replay_rounded, onPressed: _start),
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
        if (game.won) const Positioned.fill(child: IgnorePointer(child: Confetti(pieces: 40))),
      ],
    );
  }
}

/// Shakes its child side to side once.
class _Shake extends StatelessWidget {
  const _Shake({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 400),
      builder: (context, t, child) =>
          Transform.translate(offset: Offset(sin(t * pi * 6) * 8 * (1 - t), 0), child: child),
      child: child,
    );
  }
}

/// A grid tile: empty, a typed sign, or (flipping over) marked with a colour.
class _Tile extends StatefulWidget {
  const _Tile({
    super.key,
    required this.size,
    required this.letter,
    required this.sign,
    required this.result,
    required this.index,
    required this.showLetter,
    required this.won,
  });

  /// Milliseconds between the tiles of a row flipping.
  static const stagger = 260;

  final double size;
  final String? letter;
  final Sign? sign;
  final LetterResult? result;
  final int index;
  final bool showLetter;

  /// In the winning row: hops once it has flipped.
  final bool won;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> with SingleTickerProviderStateMixin {
  late final _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  Timer? _delay;

  @override
  void initState() {
    super.initState();
    // Marked before this screen opened: no flip.
    if (widget.result != null) _flip.value = 1;
  }

  @override
  void didUpdateWidget(_Tile old) {
    super.didUpdateWidget(old);
    if (old.result == null && widget.result != null) {
      _delay = Timer(Duration(milliseconds: widget.index * _Tile.stagger), () {
        if (mounted) _flip.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _flip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _flip,
      builder: (context, _) {
        final t = _flip.value;
        final back = t >= 0.5;
        final hop = widget.won && t == 1 ? 1.0 : 0.0;
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: hop),
          duration: Duration(milliseconds: 350 + widget.index * 90),
          curve: Curves.easeOut,
          builder: (context, h, child) =>
              Transform.translate(offset: Offset(0, -sin(h * pi) * widget.size * 0.25), child: child),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.002)
              ..rotateX(back ? (1 - t) * pi : t * pi),
            child: back ? _face(context, widget.result) : _face(context, null),
          ),
        );
      },
    );
  }

  Widget _face(BuildContext context, LetterResult? result) {
    final scheme = Theme.of(context).colorScheme;
    final letter = widget.letter;
    final sign = widget.sign;
    final color = result == null ? null : _colorOf(result);
    final size = widget.size;
    return TweenAnimationBuilder<double>(
      // Pops a little as a letter is typed.
      key: ValueKey(letter),
      tween: Tween(begin: letter == null || result != null ? 1 : 1.12, end: 1),
      duration: const Duration(milliseconds: 120),
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(color == null ? 2 : size * 0.07),
        decoration: BoxDecoration(
          color: color ?? scheme.surface,
          borderRadius: BorderRadius.circular(size * 0.18),
          border: color != null
              ? null
              : Border.all(color: letter == null ? scheme.outlineVariant : scheme.onSurface, width: 2),
        ),
        child: letter == null
            ? null
            : Stack(
                fit: StackFit.expand,
                children: [
                  if (sign != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(size * 0.13),
                      child: color == null
                          ? SignImage(sign, fit: BoxFit.cover, decodeWidth: size)
                          // Tinted with the result, so the colours read at a glance.
                          : ColorFiltered(
                              colorFilter: ColorFilter.mode(color.withValues(alpha: 0.45), BlendMode.srcATop),
                              child: SignImage(sign, fit: BoxFit.cover, decodeWidth: size),
                            ),
                    ),
                  if (widget.showLetter || sign == null)
                    Align(
                      alignment: sign == null ? Alignment.center : Alignment.bottomRight,
                      child: Container(
                        margin: const EdgeInsets.all(2),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: color ?? scheme.onSurface,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          letter,
                          style: TextStyle(
                            color: color != null ? Colors.white : scheme.surface,
                            fontSize: sign == null ? size * 0.45 : max(11, size * 0.24),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// A letter key: its fingerspelling sign, the letter underneath, coloured by
/// what the guesses have shown.
class _Key extends StatelessWidget {
  const _Key({
    super.key,
    required this.letter,
    required this.sign,
    required this.result,
    required this.showLetter,
    required this.onTap,
  });

  final String letter;
  final Sign? sign;
  final LetterResult? result;
  final bool showLetter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final result = this.result;
    final color = result == null ? scheme.surfaceContainerHighest : _colorOf(result);
    final sign = this.sign;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Opacity(
        opacity: result == LetterResult.absent ? 0.45 : 1,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: SizedBox(
              height: 56,
              child: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: sign == null
                            ? Center(
                                child: Text(letter, style: const TextStyle(fontWeight: FontWeight.w900)),
                              )
                            : SignImage(sign, fit: BoxFit.cover, decodeWidth: 40),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 15,
                    child: showLetter
                        ? Text(
                            letter,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: result == null ? scheme.onSurface : Colors.white,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionKey extends StatelessWidget {
  const _ActionKey({super.key, this.label, this.icon, required this.onTap});

  final String? label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: label != null ? _colors.first : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: SizedBox(
            height: 56,
            child: Center(
              child: label != null
                  ? FittedBox(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          label!,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                        ),
                      ),
                    )
                  : Icon(icon, size: 22),
            ),
          ),
        ),
      ),
    );
  }
}

/// The answer, its meaning and its fingerspelling, sign by sign.
class _WordCard extends StatelessWidget {
  const _WordCard({required this.word, required this.letters});

  final SpeedRunWord word;
  final Map<String, Sign> letters;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: _colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(
            word.word,
            style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 4),
          ),
          if (word.meaning != null)
            Text(
              '“${word.meaning}”',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontWeight: FontWeight.w700),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final (i, l) in word.word.split('').indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    children: [
                      AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: letters[l] == null
                                ? const SizedBox.shrink()
                                : SignImage(letters[l]!, fit: BoxFit.cover, decodeWidth: 60),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _DistributionBar extends StatelessWidget {
  const _DistributionBar({required this.guesses, required this.count, required this.fraction, required this.current});

  final int guesses;
  final int count;
  final double fraction;

  /// This game's bar.
  final bool current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            child: Text('$guesses', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Align(
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: fraction),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (context, f, _) => Container(
                    width: max(28, box.maxWidth * f),
                    height: 22,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: current ? _green : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        color: current ? Colors.white : scheme.onSurface,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
