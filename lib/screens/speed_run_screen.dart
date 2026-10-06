import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/speed_run_words.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';
import 'spell_run_screen.dart';

/// Fingerspelling reception practice: a word is flashed letter by letter and
/// the user types what they saw. Each word read correctly speeds up the
/// next one; three wrong answers end the run.
class SpeedRunScreen extends StatefulWidget {
  const SpeedRunScreen({super.key});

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
    setState(() {
      _letters = letters;
      // Only words whose every letter has a photo.
      _words = words.where((w) => w.word.split('').every(letters.containsKey)).toList();
      _loading = false;
    });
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
    });
    _nextWord(countdown: 3);
  }

  /// Short words first, longer ones as the speed goes up.
  SpeedRunWord _pickWord() {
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
      _lives--;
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
    if (_lives > 0) {
      _nextWord();
      return;
    }
    final newBest = UserData.instance.recordSpeedRun(words: _wordsRead, topSpeedTenths: _topSpeedTenths);
    Sfx.play(_wordsRead > 0 ? Sound.complete : Sound.wrong);
    setState(() {
      _newBest = newBest;
      _phase = _Phase.over;
    });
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('⚡ Speed Run'),
        actions: [
          if (_phase != _Phase.intro && _phase != _Phase.over)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Row(
                children: [
                  for (var i = 0; i < SpeedRunScreen.lives; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: AnimatedScale(
                        scale: i < _lives ? 1 : 0.8,
                        duration: const Duration(milliseconds: 250),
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
            : switch (_phase) {
                _Phase.intro => _intro(context),
                _Phase.over => _results(context),
                _ => _game(context),
              },
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final theme = Theme.of(context);
    final data = UserData.instance;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Center(child: Mascot(size: 150, mood: MascotMood.happy, celebrateOnStart: true)),
        const SizedBox(height: 12),
        Text(
          'Can you read fingerspelling?',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        for (final (emoji, text) in [
          ('👀', 'Watch a word spelled letter by letter'),
          ('⌨️', 'Type the word you saw'),
          ('⚡', 'Every right answer makes the next word faster'),
          ('❤️', '${SpeedRunScreen.lives} lives — a wrong answer costs one'),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 12),
                Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
              ],
            ),
          ),
        const SizedBox(height: 16),
        if (data.speedRunTopSpeed > 0)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _Stat(label: 'Top speed', value: '${SpeedRunScreen.formatSpeed(data.speedRunTopSpeed / 10)}/sec'),
                  _Stat(label: 'Most words', value: '${data.speedRunBestWords}'),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.bolt_rounded),
          label: const Text('Read it — watch & type', style: TextStyle(fontSize: 16)),
          onPressed: _words.isEmpty ? null : _start,
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.back_hand_rounded),
          label: const Text('Spell it — sign to the camera', style: TextStyle(fontSize: 16)),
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
    final stage = min(size.width - 48, size.height * 0.36);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Chip(
              avatar: const Text('⚡'),
              label: Text('${SpeedRunScreen.formatSpeed(_speed)} letters/s'),
              visualDensity: VisualDensity.compact,
            ),
            Chip(
              avatar: const Text('⭐'),
              label: Text('$_points'),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            width: stage,
            height: stage,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppTheme.radius + 8),
            ),
            clipBehavior: Clip.antiAlias,
            child: _stage(theme),
          ),
        ),
        const SizedBox(height: 20),
        ..._controls(theme),
      ],
    );
  }

  /// What's inside the square: countdown, the letter photos, or Bimo.
  Widget _stage(ThemeData theme) {
    switch (_phase) {
      case _Phase.countdown:
        return Center(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(_countdown),
            tween: Tween(begin: 1.6, end: 1),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
            child: Text(
              '$_countdown',
              style: theme.textTheme.displayLarge?.copyWith(fontWeight: FontWeight.w900, color: BimColors.blue),
            ),
          ),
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
              _Verdict.wrong => MascotMood.sad,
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
            style: theme.textTheme.titleMedium,
          ),
        ];
      case _Phase.answering:
        return [
          Text('What word was that?', textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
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
            style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 4, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(hintText: 'Type the word', border: OutlineInputBorder()),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Replay'),
                  onPressed: _replayUsed ? null : _replay,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: FilledButton(onPressed: _submit, child: const Text('Check'))),
            ],
          ),
          if (!_replayUsed)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Replay halves the points',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
          TextButton(onPressed: () => _submit(skip: true), child: const Text("Don't know")),
        ];
      default:
        final (title, color) = switch (_verdict!) {
          _Verdict.correct => ('Betul! +$_lastPoints ⭐', Colors.green),
          _Verdict.almost => ('So close! One letter off', Colors.orange),
          _Verdict.wrong => (_guess.isEmpty ? 'The word was…' : 'Not quite!', Colors.red),
        };
        return [
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: color.shade700),
          ),
          if (_spedUp)
            Text(
              'Speeding up to ${SpeedRunScreen.formatSpeed(_speed)} letters/sec ⚡',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          if (_verdict != _Verdict.correct && _guess.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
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
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _continue,
            child: Text(_lives > 0 ? 'Next word' : 'See results'),
          ),
        ];
    }
  }

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final good = _wordsRead >= 3;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: Mascot(
            size: 150,
            mood: good ? MascotMood.happy : (_wordsRead == 0 ? MascotMood.sad : MascotMood.idle),
            celebrateOnStart: good,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _wordsRead == 0
              ? "Don't give up — try again!"
              : good
              ? 'Hebat! Quick eyes! 🎉'
              : 'Nice try — keep practising!',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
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
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _Stat(label: 'Words read', value: '$_wordsRead'),
                _Stat(
                  label: 'Top speed',
                  value: _topSpeedTenths == 0 ? '–' : '${SpeedRunScreen.formatSpeed(_topSpeedTenths / 10)}/sec',
                ),
                _Stat(label: 'Points', value: '$_points'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.bolt_rounded),
          label: const Text('Play again'),
          onPressed: _start,
        ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
      ],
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
class _WordReview extends StatelessWidget {
  const _WordReview({required this.word, required this.guess, required this.letters});

  final String word;
  final String guess;
  final Map<String, Sign> letters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < word.length; i++)
          () {
            final ok = i < guess.length && guess[i] == word[i];
            final color = ok ? Colors.green : Colors.red;
            return Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    border: Border.all(color: color, width: 2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SignImage(letters[word[i]]!, fit: BoxFit.cover, decodeWidth: 44),
                ),
                const SizedBox(height: 2),
                Text(
                  word[i],
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: color.shade700),
                ),
              ],
            );
          }(),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Shares the row equally and shrinks on narrow phones.
    return Expanded(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          children: [
            Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text(label, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
