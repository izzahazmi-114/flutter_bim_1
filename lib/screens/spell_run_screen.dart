import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubits/recognition_cubit.dart';
import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/speed_run_words.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../widgets/mascot.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

/// Speed Run, the other way round: a word is shown and the user fingerspells
/// it to the camera, letter by letter, as many words as possible in
/// [SpellRunScreen.seconds].
class SpellRunScreen extends StatefulWidget {
  const SpellRunScreen({super.key});

  static const seconds = 60;

  /// Stuck this long on a letter: show its picture as a hint.
  static const hintAfter = Duration(seconds: 4);

  /// Longest word asked; long words are tiring to fingerspell in a race.
  static const maxLetters = 6;

  @override
  State<SpellRunScreen> createState() => _SpellRunScreenState();
}

enum _Phase { loading, playing, over }

enum SpellStep { ignored, letter, word }

/// Matches the camera's stable letters against a word, one letter at a time.
/// The same letter twice in a row (MAAF) only counts again after the hand
/// relaxes or shows another sign, so one long hold isn't two letters.
class SpellTracker {
  SpellTracker(this.word);

  final String word;
  int done = 0;
  String? _waitForChange;

  bool get finished => done == word.length;

  /// Feed every change of the stable label (null = no sign).
  SpellStep add(String? label) {
    if (label != _waitForChange) _waitForChange = null;
    if (finished || label == null || _waitForChange != null || label != word[done]) return SpellStep.ignored;
    done++;
    _waitForChange = label;
    return finished ? SpellStep.word : SpellStep.letter;
  }
}

class _SpellRunScreenState extends State<SpellRunScreen> {
  final _random = Random();
  final _camera = RecognitionCubit(mode: SignMode.alphabet);
  final _used = <String>{};

  Map<String, Sign> _letters = {};
  List<SpeedRunWord> _words = [];
  _Phase _phase = _Phase.loading;

  SpeedRunWord? _word;
  SpellTracker? _tracker;
  int _wordsSpelled = 0;
  int _lettersSigned = 0;
  int _left = SpellRunScreen.seconds;
  bool _newBest = false;
  bool _hint = false;

  Timer? _clock;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final (signs, words) = await (SignRepository.instance.all(), SpeedRunWords.instance.all()).wait;
    // Letters the camera can recognise. J and Z are signed with a movement
    // the handshape model can't follow, so words with them are left out.
    final letters = {
      for (final s in signs)
        if (s.mode == SignMode.alphabet && s.recognizable && s.label.length == 1 && !'JZ'.contains(s.label))
          s.label: s,
    };
    if (!mounted) return;
    setState(() {
      _letters = letters;
      _words = [
        for (final w in words)
          if (w.word.length <= SpellRunScreen.maxLetters && w.word.split('').every(letters.containsKey)) w,
      ];
    });
    await _camera.start();
    if (mounted) _start();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _hintTimer?.cancel();
    _camera.close();
    super.dispose();
  }

  void _start() {
    _used.clear();
    setState(() {
      _phase = _Phase.playing;
      _wordsSpelled = 0;
      _lettersSigned = 0;
      _left = SpellRunScreen.seconds;
      _newBest = false;
    });
    _nextWord();
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) _finish();
    });
  }

  /// Shorter words first, longer ones once the user is warmed up.
  void _nextWord() {
    if (_words.isEmpty) return;
    final maxLen = _wordsSpelled < 2 ? 4 : _wordsSpelled < 5 ? 5 : SpellRunScreen.maxLetters;
    var pool = _words.where((w) => w.word.length <= maxLen && !_used.contains(w.word)).toList();
    if (pool.isEmpty) pool = _words.where((w) => !_used.contains(w.word)).toList();
    if (pool.isEmpty) {
      _used.clear();
      pool = _words;
    }
    final word = pool[_random.nextInt(pool.length)];
    _used.add(word.word);
    setState(() {
      _word = word;
      _tracker = SpellTracker(word.word);
    });
    _camera.reset();
    _restartHint();
  }

  void _restartHint() {
    _hintTimer?.cancel();
    setState(() => _hint = false);
    _hintTimer = Timer(SpellRunScreen.hintAfter, () {
      if (mounted && _phase == _Phase.playing) setState(() => _hint = true);
    });
  }

  void _onLetter(String? label) {
    final tracker = _tracker;
    if (_phase != _Phase.playing || tracker == null) return;
    switch (tracker.add(label)) {
      case SpellStep.ignored:
        return;
      case SpellStep.letter:
        _lettersSigned++;
        Sfx.play(Sound.correct);
        setState(() {});
        _restartHint();
      case SpellStep.word:
        _lettersSigned++;
        _wordsSpelled++;
        Sfx.play(Sound.complete);
        setState(() {});
        _hintTimer?.cancel();
        Timer(const Duration(milliseconds: 700), () {
          if (mounted && _phase == _Phase.playing) _nextWord();
        });
    }
  }

  void _skip() {
    Sfx.play(Sound.wrong);
    _nextWord();
  }

  void _finish() {
    if (_phase != _Phase.playing) return;
    _clock?.cancel();
    _hintTimer?.cancel();
    final best = UserData.instance.recordSpellRun(words: _wordsSpelled, letters: _lettersSigned);
    Sfx.play(_wordsSpelled > 0 ? Sound.complete : Sound.wrong);
    setState(() {
      _newBest = best;
      _phase = _Phase.over;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _camera),
        BlocProvider.value(value: _camera.frames),
      ],
      child: BlocListener<RecognitionCubit, RecognitionState>(
        listenWhen: (p, c) => p.stableLabel != c.stableLabel,
        listener: (context, state) => _onLetter(state.stableLabel),
        child: Scaffold(
          appBar: AppBar(
            title: const Text('✋ Spell it'),
            actions: [
              if (_phase == _Phase.playing)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(
                    child: Text(
                      '⏱ $_left s',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: _left <= 10 ? Colors.red : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          body: SafeArea(
            child: switch (_phase) {
              _Phase.loading => const Center(child: CircularProgressIndicator()),
              _Phase.playing => _playing(context),
              _Phase.over => _results(context),
            },
          ),
        ),
      ),
    );
  }

  Widget _playing(BuildContext context) {
    final theme = Theme.of(context);
    final word = _word;
    final tracker = _tracker;
    if (word == null || tracker == null) {
      return const Center(
        child: Padding(padding: EdgeInsets.all(24), child: Text('No words to spell yet — ask an admin to add some.')),
      );
    }
    final next = tracker.finished ? null : _letters[word.word[tracker.done]];
    return Column(
      children: [
        LinearProgressIndicator(value: _left / SpellRunScreen.seconds, minHeight: 4),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Fingerspell:', style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 6),
                    _LetterSlots(word: word.word, done: tracker.done),
                    if (word.meaning?.trim().isNotEmpty ?? false)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(word.meaning!.trim(), style: theme.textTheme.bodySmall),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Hint: the next letter's picture, after being stuck a while.
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _hint && next != null
                    ? Column(
                        key: ValueKey(next.label),
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SignImage(next, width: 72, height: 72, fit: BoxFit.cover, decodeWidth: 72),
                          ),
                          Text('Hint: ${next.label}', style: theme.textTheme.labelSmall),
                        ],
                      )
                    : const SizedBox(width: 72, height: 90),
              ),
            ],
          ),
        ),
        const Expanded(child: RecognitionCamera()),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Text('✅ $_wordsSpelled words', style: theme.textTheme.titleMedium),
              const Spacer(),
              TextButton.icon(onPressed: _skip, icon: const Icon(Icons.skip_next_rounded), label: const Text('Skip')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final good = _wordsSpelled >= 3;
    final data = UserData.instance;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: Mascot(
            size: 150,
            mood: good ? MascotMood.proud : (_wordsSpelled == 0 ? MascotMood.oops : MascotMood.idle),
            celebrateOnStart: good,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _wordsSpelled == 0
              ? "Time's up — try again!"
              : good
              ? 'Hebat! Fast fingers! 🎉'
              : 'Nice — keep practising!',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        if (_wordsSpelled > 0) XpChip(UserData.spellRunXp(_wordsSpelled)),
        if (_newBest)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Center(
              child: Chip(avatar: Icon(Icons.emoji_events, color: Colors.amber), label: Text('New best!')),
            ),
          ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                _Stat(label: 'Words', value: '$_wordsSpelled'),
                _Stat(label: 'Letters', value: '$_lettersSigned'),
                _Stat(label: 'Best', value: '${data.spellRunBestWords}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.replay_rounded),
          label: const Text('Play again'),
          onPressed: _start,
        ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
      ],
    );
  }
}

/// The word as letter boxes: signed letters filled in, the next one outlined.
class _LetterSlots extends StatelessWidget {
  const _LetterSlots({required this.word, required this.done});

  final String word;
  final int done;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < word.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 40,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: i < done ? BimColors.teal : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: i == done ? Border.all(color: BimColors.blue, width: 3) : null,
            ),
            child: AnimatedScale(
              scale: i < done ? 1.1 : 1,
              duration: const Duration(milliseconds: 200),
              child: Text(
                word[i],
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: i < done ? Colors.white : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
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
    return Expanded(
      child: Column(
        children: [
          Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
