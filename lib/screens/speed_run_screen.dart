import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/duel_service.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/speed_run_words.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../widgets/confetti.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';
import 'duel_result_screen.dart';
import 'spell_run_screen.dart';

/// Fingerspelling reception practice: a word is flashed letter by letter and
/// the user types what they saw. Each word read correctly speeds up the
/// next one; three wrong answers end the run.
class SpeedRunScreen extends StatefulWidget {
  const SpeedRunScreen({super.key, this.duel});

  /// Play this Friend Duel's ten words, in order and without lives; the
  /// points are sent to the duel at the end.
  final Duel? duel;

  /// Letters per second for each level; one level up per word read.
  static const speeds = [1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 5.0, 6.0];

  static const lives = 3;

  /// "1.5" or "2" letters per second.
  static String formatSpeed(double s) => s == s.roundToDouble() ? '${s.toInt()}' : '$s';

  @override
  State<SpeedRunScreen> createState() => _SpeedRunScreenState();
}

enum _Phase { intro, countdown, playing, answering, feedback, over }

enum _Verdict { correct, almost, wrong }

class _SpeedRunScreenState extends State<SpeedRunScreen> {
  final _random = Random();
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _bimo = MascotController();
  final _used = <String>{};

  Map<String, Sign> _letters = {};
  List<SpeedRunWord> _words = [];
  bool _loading = true;

  _Phase _phase = _Phase.intro;
  int _level = 0;
  int _lives = SpeedRunScreen.lives;
  int _wordsRead = 0;
  int _points = 0;
  int _topSpeedTenths = 0;
  bool _newBest = false;

  String _word = '';
  String? _meaning;
  String _guess = '';
  int _shown = -1; // letter on screen while playing, -1 = none
  int _countdown = 3;
  bool _replayUsed = false;
  _Verdict? _verdict;
  int _lastPoints = 0;
  bool _spedUp = false;

  /// Bumped to cancel a playback that is still running.
  int _run = 0;

  /// Duel mode: next word to play, and time since the first one.
  int _duelIndex = 0;
  final _duelClock = Stopwatch();

  bool get _isDuel => widget.duel != null;

  /// Another word to come: in a duel until all are played, else while alive.
  bool get _hasNext => _isDuel ? _duelIndex < _words.length : _lives > 0;

  double get _speed => SpeedRunScreen.speeds[_level];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final (signs, words) = await (SignRepository.instance.all(), SpeedRunWords.instance.all()).wait;
    final letters = {
      for (final s in signs)
        if (s.mode == SignMode.alphabet && s.label.length == 1) s.label.toUpperCase(): s,
    };
    if (!mounted) return;
    // Decode every letter now so fast playback never waits on an image.
    for (final s in letters.values) {
      precacheImage(s.imageProvider, context);
    }
    final duelWords = widget.duel?.words;
    setState(() {
      _letters = letters;
      // Only words whose every letter has a photo.
      _words = (duelWords ?? words).where((w) => w.word.split('').every(letters.containsKey)).toList();
      _loading = false;
    });
    if (duelWords != null) _start();
  }

  @override
  void dispose() {
    _run++;
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ---- Game flow -------------------------------------------------------------

  void _start() {
    setState(() {
      _level = 0;
      _lives = SpeedRunScreen.lives;
      _wordsRead = 0;
      _points = 0;
      _topSpeedTenths = 0;
      _newBest = false;
      _used.clear();
      _duelIndex = 0;
    });
    _duelClock
      ..reset()
      ..start();
    _nextWord(countdown: 3);
  }

  /// Short words first, longer ones as the speed goes up.
  SpeedRunWord _pickWord() {
    if (_isDuel) return _words[_duelIndex++];
    final group = _level < 2
        ? WordLength.short
        : _level < 5
        ? WordLength.medium
        : WordLength.long;
    var pool = _words.where((w) => w.length == group).toList();
    // An admin may have left a group empty; use any word then.
    if (pool.isEmpty) pool = _words;
    final fresh = pool.where((w) => !_used.contains(w.word)).toList();
    final choices = fresh.isNotEmpty ? fresh : pool;
    final word = choices[_random.nextInt(choices.length)];
    _used.add(word.word);
    return word;
  }

  void _nextWord({int countdown = 1}) {
    _input.clear();
    final next = _pickWord();
    setState(() {
      _word = next.word;
      _meaning = next.meaning;
      _replayUsed = false;
      _verdict = null;
    });
    _play(countdown: countdown);
  }

  Future<void> _play({required int countdown}) async {
    final run = ++_run;
    bool cancelled() => run != _run || !mounted;

    for (var i = countdown; i > 0; i--) {
      setState(() {
        _phase = _Phase.countdown;
        _countdown = i;
      });
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (cancelled()) return;
    }
    setState(() {
      _phase = _Phase.playing;
      _shown = -1;
    });
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final perLetter = Duration(milliseconds: (1000 / _speed).round());
    for (var i = 0; i < _word.length; i++) {
      if (cancelled()) return;
      setState(() => _shown = i);
      await Future<void>.delayed(perLetter);
    }
    if (cancelled()) return;
    setState(() {
      _phase = _Phase.answering;
      _shown = -1;
    });
    _focus.requestFocus();
  }

  void _replay() {
    setState(() => _replayUsed = true);
    _play(countdown: 0);
  }

  void _submit({bool skip = false}) {
    final guess = skip ? '' : SpeedRunWords.normalize(_input.text);
    if (!skip && guess.isEmpty) return;
    _focus.unfocus();

    final _Verdict verdict;
    var points = 0;
    var spedUp = false;
    if (guess == _word) {
      verdict = _Verdict.correct;
      // Longer words and higher speeds are worth more; a replay halves it.
      points = _word.length * (_level + 1) ~/ (_replayUsed ? 2 : 1);
      _wordsRead++;
      _points += points;
      // A replayed word was seen twice, so it doesn't count for top speed.
      if (!_replayUsed) _topSpeedTenths = max(_topSpeedTenths, (_speed * 10).round());
      if (_level < SpeedRunScreen.speeds.length - 1) {
        _level++;
        spedUp = true;
      }
      Sfx.play(Sound.correct);
    } else if (_word.length >= 5 && _distance(guess, _word) == 1) {
      // One letter off on a long word: no life lost, no points.
      verdict = _Verdict.almost;
      HapticFeedback.lightImpact();
    } else {
      verdict = _Verdict.wrong;
      if (!_isDuel) _lives--;
      Sfx.play(Sound.wrong);
    }

    setState(() {
      _phase = _Phase.feedback;
      _guess = guess;
      _verdict = verdict;
      _lastPoints = points;
      _spedUp = spedUp;
    });
    if (verdict == _Verdict.correct) _bimo.celebrate();
  }

  void _continue() {
    if (_hasNext) {
      _nextWord();
      return;
    }
    if (_isDuel) {
      _sendDuel();
      return;
    }
    final newBest = UserData.instance.recordSpeedRun(words: _wordsRead, topSpeedTenths: _topSpeedTenths);
    Sfx.play(_wordsRead > 0 ? Sound.complete : Sound.wrong);
    setState(() {
      _newBest = newBest;
      _phase = _Phase.over;
    });
  }

  /// Duel mode: save the points to the duel, then show who won.
  Future<void> _sendDuel({bool gaveUp = false}) async {
    _run++;
    _duelClock.stop();
    final duel = widget.duel!;
    while (mounted) {
      try {
        await DuelService.submitGame(
          duel.id,
          score: _points,
          timeMs: _duelClock.elapsedMilliseconds,
          stats: {'words': _wordsRead, 'topSpeed': _topSpeedTenths, 'total': _words.length},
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
    if (!gaveUp) UserData.instance.recordSpeedRun(words: _wordsRead, topSpeedTenths: _topSpeedTenths);
    UserData.instance.countDuelPlayed();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DuelResultScreen(duelId: duel.id)));
  }

  /// Leaving a duel early sends the points so far.
  Future<void> _leaveDuel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave the duel?'),
        content: const Text('Words you haven\'t played will score 0.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep playing')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Leave')),
        ],
      ),
    );
    if (ok == true && mounted) await _sendDuel(gaveUp: true);
  }

  /// Edit distance (insertions, deletions, substitutions).
  static int _distance(String a, String b) {
    var prev = List.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = [i, ...List.filled(b.length, 0)];
      for (var j = 1; j <= b.length; j++) {
        cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)].reduce(min);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  // ---- UI --------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final inGame = _phase != _Phase.intro && _phase != _Phase.over;
    return PopScope(
      canPop: !_isDuel || !inGame,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leaveDuel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isDuel ? '⚔️ Speed Run Duel' : '⚡ Speed Run'),
          actions: [
            if (_isDuel && inGame)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    'Word ${max(1, _duelIndex)}/${_words.length}',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
              )
            else if (inGame)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Row(
                  children: [
                    for (var i = 0; i < SpeedRunScreen.lives; i++)
                      Padding(
                        padding: const EdgeInsets.only(left: 2),
                        child: AnimatedScale(
                          scale: i < _lives ? 1 : 0.7,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutBack,
                          child: Text(i < _lives ? '❤️' : '🤍', style: const TextStyle(fontSize: 20)),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: switch (_phase) {
                    _Phase.intro => KeyedSubtree(key: const ValueKey('intro'), child: _intro(context)),
                    _Phase.over => KeyedSubtree(key: const ValueKey('over'), child: _results(context)),
                    _ => KeyedSubtree(key: const ValueKey('game'), child: _game(context)),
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
        const _SpeedHero(),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.3,
          children: const [
            _RuleTile(emoji: '👀', text: 'Watch a word being spelled'),
            _RuleTile(emoji: '⌨️', text: 'Type the word you saw'),
            _RuleTile(emoji: '⚡', text: 'Right answers make it faster'),
            _RuleTile(emoji: '❤️', text: '${SpeedRunScreen.lives} lives to lose'),
          ],
        ),
        if (data.speedRunTopSpeed > 0) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  emoji: '🏎️',
                  label: 'Top speed',
                  value: '${SpeedRunScreen.formatSpeed(data.speedRunTopSpeed / 10)}/s',
                  color: _pink,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(emoji: '📖', label: 'Most words', value: '${data.speedRunBestWords}', color: _amber),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        GlowButton(
          label: 'Read it — watch & type',
          icon: Icons.bolt_rounded,
          colors: const [_pink, _amber],
          onPressed: _words.isEmpty ? null : _start,
        ),
        const SizedBox(height: 10),
        _OutlineGradientButton(
          label: 'Spell it — sign to the camera',
          icon: Icons.back_hand_rounded,
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SpellRunScreen())),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            data.spellRunBestWords > 0
                ? 'Spell it best: ${data.spellRunBestWords} words in a minute'
                : 'Fingerspell as many words as you can in a minute',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _game(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final stage = min(size.width - 48, size.height * 0.34);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _Speedometer(level: _level, speed: _speed),
            const Spacer(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('POINTS', style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.5)),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: _points.toDouble()),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => ShaderMask(
                    shaderCallback: (r) => const LinearGradient(colors: [_pink, _amber]).createShader(r),
                    child: Text(
                      '⭐ ${v.round()}',
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
                Text('$_wordsRead words', style: theme.textTheme.bodySmall),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            width: stage + 8,
            height: stage + 8,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_pink, _amber],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(AppTheme.radius + 12),
              boxShadow: [BoxShadow(color: _pink.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 6))],
            ),
            child: Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppTheme.radius + 8),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_phase == _Phase.playing) _SpeedLines(speed: _speed),
                  _stage(theme),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 12,
          child: _phase == _Phase.playing ? _LetterDots(count: _word.length, shown: _shown) : null,
        ),
        const SizedBox(height: 12),
        ..._controls(theme),
      ],
    );
  }

  /// What's inside the square: countdown, the letter photos, or Bimo.
  Widget _stage(ThemeData theme) {
    switch (_phase) {
      case _Phase.countdown:
        return Center(
          child: _CountdownRing(key: ValueKey(_countdown), value: _countdown),
        );
      case _Phase.playing:
        if (_shown < 0) return const SizedBox.expand();
        final perLetter = 1000 / _speed;
        return _LetterFrame(
          key: ValueKey(_shown),
          sign: _letters[_word[_shown]]!,
          // Real signers bounce or slide a double letter; show that with a hop.
          repeated: _shown > 0 && _word[_shown] == _word[_shown - 1],
          duration: Duration(milliseconds: min(160, perLetter * 0.4).round()),
        );
      case _Phase.answering:
        return const Center(child: Mascot(size: 150));
      default:
        return Center(
          child: Mascot(
            size: 150,
            controller: _bimo,
            mood: switch (_verdict) {
              _Verdict.correct => MascotMood.happy,
              _Verdict.wrong => MascotMood.oops,
              _ => MascotMood.idle,
            },
          ),
        );
    }
  }

  List<Widget> _controls(ThemeData theme) {
    switch (_phase) {
      case _Phase.countdown || _Phase.playing:
        return [
          Text(
            _phase == _Phase.countdown ? 'Get ready…' : 'Watch closely 👀',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ];
      case _Phase.answering:
        return [
          Text(
            'What word was that?',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _input,
            focusNode: _focus,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword, // no predictive text
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[a-zA-Z ]'))],
            style: theme.textTheme.headlineMedium?.copyWith(letterSpacing: 6, fontWeight: FontWeight.w900),
            decoration: InputDecoration(
              hintText: 'TYPE IT',
              hintStyle: TextStyle(letterSpacing: 4, color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5)),
              filled: true,
              fillColor: _pink.withValues(alpha: 0.06),
              contentPadding: const EdgeInsets.symmetric(vertical: 16),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: _pink.withValues(alpha: 0.35), width: 2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: _pink, width: 2.5),
              ),
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Replay'),
                  onPressed: _replayUsed ? null : _replay,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GlowButton(
                  label: 'Check',
                  icon: Icons.check_rounded,
                  colors: const [_pink, _amber],
                  onPressed: _submit,
                ),
              ),
            ],
          ),
          if (!_replayUsed)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Replay halves the points', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
            ),
          TextButton(onPressed: () => _submit(skip: true), child: const Text("Don't know")),
        ];
      default:
        return [
          _VerdictCard(
            verdict: _verdict!,
            points: _lastPoints,
            noGuess: _guess.isEmpty,
            spedUp: _spedUp ? SpeedRunScreen.formatSpeed(_speed) : null,
          ),
          if (_verdict != _Verdict.correct && _guess.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('You typed: $_guess', textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            ),
          if (_meaning?.trim().isNotEmpty ?? false)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '$_word = ${_meaning!.trim()}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
              ),
            ),
          const SizedBox(height: 12),
          _WordReview(word: _word, guess: _guess, letters: _letters),
          const SizedBox(height: 16),
          GlowButton(
            label: _hasNext ? 'Next word' : 'See results',
            icon: _hasNext ? Icons.arrow_forward_rounded : Icons.flag_rounded,
            colors: const [_pink, _amber],
            onPressed: _continue,
          ),
        ];
    }
  }

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final good = _wordsRead >= 3;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_pink, _amber],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  Mascot(
                    size: 110,
                    mood: good ? MascotMood.proud : (_wordsRead == 0 ? MascotMood.oops : MascotMood.idle),
                    celebrateOnStart: good,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _wordsRead == 0
                        ? "Don't give up — try again!"
                        : good
                        ? 'Hebat! Quick eyes! 🎉'
                        : 'Nice try — keep practising!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: _wordsRead.toDouble()),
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
                    _wordsRead == 1 ? 'word read' : 'words read',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            if (_wordsRead > 0) XpChip(UserData.speedRunXp(_wordsRead)),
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
                    emoji: '🏎️',
                    label: 'Top speed',
                    value: _topSpeedTenths == 0 ? '–' : '${SpeedRunScreen.formatSpeed(_topSpeedTenths / 10)}/s',
                    color: _pink,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(emoji: '⭐', label: 'Points', value: '$_points', color: _amber),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(
                    emoji: '⚡',
                    label: 'Level',
                    value: '${_level + 1}/${SpeedRunScreen.speeds.length}',
                    color: const Color(0xFF8B5CF6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            GlowButton(label: 'Play again', icon: Icons.bolt_rounded, colors: const [_pink, _amber], onPressed: _start),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Done', style: theme.textTheme.titleSmall),
            ),
          ],
        ),
        if (good) const Positioned.fill(child: Confetti(pieces: 50)),
      ],
    );
  }
}

const _pink = Color(0xFFEC4899);
const _amber = Color(0xFFF59E0B);

// ---- Intro ---------------------------------------------------------------------

/// Gradient banner with Bimo and racing speed lines streaking past.
class _SpeedHero extends StatefulWidget {
  const _SpeedHero();

  @override
  State<_SpeedHero> createState() => _SpeedHeroState();
}

class _SpeedHeroState extends State<_SpeedHero> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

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
    return Container(
      height: 200,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_pink, _amber], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(28),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _anim,
            builder: (context, _) => CustomPaint(painter: _StreaksPainter(_anim.value, alpha: 0.35)),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                AnimatedBuilder(
                  animation: _anim,
                  // Leaning forward and bobbing, like running fast.
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, -4 * sin(_anim.value * 2 * pi * 2).abs()),
                    child: Transform.rotate(angle: 0.12, child: child),
                  ),
                  child: const Mascot(size: 120, mood: MascotMood.happy),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Speed Run',
                        style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, height: 1),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Can you read fingerspelling fast?',
                        style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ],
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

/// Horizontal speed streaks flying right to left. [t] loops 0 → 1.
class _StreaksPainter extends CustomPainter {
  _StreaksPainter(this.t, {this.alpha = 0.3, this.speed = 1});

  final double t;
  final double alpha;
  final double speed;

  static final _lines = List.generate(14, (i) {
    final r = Random(i * 13 + 5);
    return (r.nextDouble(), r.nextDouble(), 30 + r.nextDouble() * 70, 1 + r.nextDouble() * 2.5, 0.6 + r.nextDouble());
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (final (y, offset, length, width, v) in _lines) {
      final x = (1 - ((t * v * speed + offset) % 1)) * (size.width + length) - length;
      paint
        ..color = Colors.white.withValues(alpha: alpha * (0.4 + 0.6 * v / 1.6))
        ..strokeWidth = width;
      canvas.drawLine(Offset(x, y * size.height), Offset(x + length, y * size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_StreaksPainter old) => old.t != t;
}

class _RuleTile extends StatelessWidget {
  const _RuleTile({required this.emoji, required this.text});

  final String emoji;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: _pink.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// White button with a pink → amber border, for the second choice.
class _OutlineGradientButton extends StatelessWidget {
  const _OutlineGradientButton({required this.label, required this.icon, required this.onPressed});

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_pink, _amber]),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: 52,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: _pink),
                const SizedBox(width: 8),
                // Shrinks with large text sizes rather than overflowing.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: const TextStyle(color: _pink, fontSize: 16, fontWeight: FontWeight.w800),
                    ),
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

// ---- Game ----------------------------------------------------------------------

/// Half-circle gauge: the needle sweeps up as the speed level rises.
class _Speedometer extends StatelessWidget {
  const _Speedometer({required this.level, required this.speed});

  final int level;
  final double speed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final target = level / (SpeedRunScreen.speeds.length - 1);
    return SizedBox(
      width: 120,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 120,
            height: 64,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: target),
              duration: const Duration(milliseconds: 900),
              curve: Curves.elasticOut,
              builder: (context, v, _) => CustomPaint(
                painter: _GaugePainter(
                  v,
                  track: theme.colorScheme.surfaceContainerHighest,
                  needle: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: SpeedRunScreen.formatSpeed(speed),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                TextSpan(text: ' letters/s', style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.value, {required this.track, required this.needle});

  final double value;
  final Color track;
  final Color needle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 6);
    final radius = size.width / 2 - 8;
    final arc = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      arc,
      pi,
      pi,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
    final v = value.clamp(0.0, 1.0);
    if (v > 0) {
      canvas.drawArc(
        arc,
        pi,
        pi * v,
        false,
        Paint()
          ..shader = const SweepGradient(
            startAngle: pi,
            endAngle: 2 * pi,
            colors: [Color(0xFF22C55E), _amber, _pink],
          ).createShader(arc)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round,
      );
    }
    // The needle may overshoot a little with the bounce.
    final angle = pi + pi * value.clamp(-0.05, 1.05);
    final tip = center + Offset(cos(angle), sin(angle)) * (radius - 10);
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..color = needle
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, 6, Paint()..color = _pink);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.value != value || old.track != track;
}

/// Speed streaks behind the letters while a word plays; faster at higher speeds.
class _SpeedLines extends StatefulWidget {
  const _SpeedLines({required this.speed});

  final double speed;

  @override
  State<_SpeedLines> createState() => _SpeedLinesState();
}

class _SpeedLinesState extends State<_SpeedLines> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(seconds: 2));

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
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) => CustomPaint(painter: _StreaksPainter(_anim.value, alpha: 0.5, speed: widget.speed)),
      ),
    );
  }
}

/// One dot per letter; lit dots are letters already shown.
class _LetterDots extends StatelessWidget {
  const _LetterDots({required this.count, required this.shown});

  final int count;
  final int shown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == shown ? 22 : 10,
            height: 10,
            decoration: BoxDecoration(
              gradient: i <= shown ? const LinearGradient(colors: [_pink, _amber]) : null,
              color: i <= shown ? null : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
    );
  }
}

/// 3, 2, 1 with a ring that fills around the number.
class _CountdownRing extends StatelessWidget {
  const _CountdownRing({super.key, required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 550),
      builder: (context, t, _) => SizedBox(
        width: 140,
        height: 140,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: t,
                strokeWidth: 8,
                strokeCap: StrokeCap.round,
                color: _pink,
                backgroundColor: _pink.withValues(alpha: 0.12),
              ),
            ),
            Transform.scale(
              scale: 1.6 - 0.6 * Curves.easeOutBack.transform(t.clamp(0, 1)),
              child: ShaderMask(
                shaderCallback: (r) => const LinearGradient(colors: [_pink, _amber]).createShader(r),
                child: Text(
                  '$value',
                  style: const TextStyle(color: Colors.white, fontSize: 72, fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Coloured card after an answer, popping in: right, almost or wrong.
class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.verdict, required this.points, required this.noGuess, required this.spedUp});

  final _Verdict verdict;
  final int points;
  final bool noGuess;

  /// New speed if this answer sped the game up.
  final String? spedUp;

  @override
  Widget build(BuildContext context) {
    final (emoji, title, colors) = switch (verdict) {
      _Verdict.correct => ('🎉', 'Betul!', const [Color(0xFF22C55E), Color(0xFF14B8A6)]),
      _Verdict.almost => ('🤏', 'So close! One letter off', const [Color(0xFFF59E0B), Color(0xFFF97316)]),
      _Verdict.wrong => ('😮', noGuess ? 'The word was…' : 'Not quite!', const [Color(0xFFEF4444), Color(0xFFEC4899)]),
    };
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.scale(
        scale: 0.7 + 0.3 * t,
        child: Opacity(opacity: t.clamp(0, 1), child: child),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: colors.first.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 5)),
          ],
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 34)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                  if (spedUp != null)
                    Text(
                      '⚡ Speeding up to $spedUp letters/s',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.95), fontWeight: FontWeight.w700),
                    ),
                ],
              ),
            ),
            if (points > 0)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 800),
                curve: const Interval(0.3, 1, curve: Curves.elasticOut),
                builder: (context, t, child) => Transform.scale(scale: t, child: child),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    '+$points ⭐',
                    style: TextStyle(color: colors.first, fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One letter photo popping in. A repeated letter also slides in sideways.
class _LetterFrame extends StatelessWidget {
  const _LetterFrame({super.key, required this.sign, required this.repeated, required this.duration});

  final Sign sign;
  final bool repeated;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOut,
      builder: (context, t, child) => Transform.translate(
        offset: Offset(repeated ? 36 * (1 - t) : 0, 0),
        child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
      ),
      child: SignImage(sign, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
    );
  }
}

/// The answer as small letter photos, each marked right or wrong against
/// what the user typed, so they can see which handshapes they mixed up.
/// The tiles flip in one after another.
class _WordReview extends StatelessWidget {
  const _WordReview({required this.word, required this.guess, required this.letters});

  final String word;
  final String guess;
  final Map<String, Sign> letters;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < word.length; i++)
          () {
            final ok = i < guess.length && guess[i] == word[i];
            final color = ok ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
            final delay = 200 + 90 * i;
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: delay + 350),
              curve: Interval(delay / (delay + 350), 1, curve: Curves.easeOutBack),
              builder: (context, t, child) => Opacity(
                opacity: t.clamp(0, 1),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.002)
                    ..rotateY((1 - t) * pi / 2),
                  child: child,
                ),
              ),
              child: Container(
                width: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color, width: 2),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    SizedBox(
                      width: 48,
                      height: 44,
                      child: SignImage(letters[word[i]]!, fit: BoxFit.cover, decodeWidth: 48),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        word[i],
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: color),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }(),
      ],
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
