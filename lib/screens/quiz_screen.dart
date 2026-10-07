import 'dart:async';
import '../theme/app_theme.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubits/recognition_cubit.dart';
import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/mascot.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

/// [review] asks the signs due in the review schedule, as picture questions.
enum QuizType { picture, camera, review }

class QuizScreen extends StatefulWidget {
  /// [mode] null = all categories (not for the camera quiz).
  const QuizScreen({super.key, required this.type, this.mode}) : assert(type != QuizType.camera || mode != null);

  final QuizType type;
  final SignMode? mode;

  static String quizId(QuizType type, SignMode? mode) => '${type.name}:${mode?.name ?? 'all'}';

  static const pictureQuestions = 10;
  static const cameraQuestions = 5;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final _random = Random();
  List<Sign> _pool = [];
  List<Sign> _questions = [];
  final _results = <bool>[];
  int _index = 0;
  bool _loaded = false;

  /// Review: signs missed this session, asked once more at the end.
  final _retried = <String>{};

  RecognitionCubit? _camera;
  bool _cameraSolved = false;
  bool _showHint = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await SignRepository.instance.all();
    if (widget.type == QuizType.review) {
      final due = UserData.instance.dueForReview(all);
      setState(() {
        _pool = all;
        _questions = due.take(UserData.reviewSessionSize).toList();
        _loaded = true;
      });
      return;
    }
    final pool = [
      for (final s in all)
        if ((widget.mode == null || s.mode == widget.mode) &&
            // The camera quiz can only ask for signs the model can detect.
            (widget.type == QuizType.picture || s.recognizable))
          s,
    ];
    final n = widget.type == QuizType.picture ? QuizScreen.pictureQuestions : QuizScreen.cameraQuestions;
    // The picture quiz shows the sign's picture, so skip words without one.
    final questions = [
      for (final s in pool)
        if (widget.type == QuizType.camera || s.hasImage) s,
    ]..shuffle(_random);
    if (widget.type == QuizType.camera) {
      _camera = RecognitionCubit(mode: widget.mode!)..start();
    }
    setState(() {
      _pool = pool;
      _questions = questions.take(min(n, questions.length)).toList();
      _loaded = true;
    });
  }

  Sign get _current => _questions[_index];

  void _answer(bool correct) {
    UserData.instance.recordAnswer(_current, correct: correct);
    if (widget.type == QuizType.review && !correct && _retried.add(_current.key)) {
      // Ending on a right answer helps it stick.
      _questions.add(_current);
    }
    _results.add(correct);
    if (_results.length == _questions.length) {
      _finish();
    } else {
      setState(() {
        _index++;
        _cameraSolved = false;
        _showHint = false;
      });
      _camera?.reset();
    }
  }

  void _onCameraSign(Sign sign) {
    if (_cameraSolved || _questions.isEmpty) return;
    if (sign.key == _current.key) {
      setState(() => _cameraSolved = true);
      Sfx.play(Sound.correct);
      UserData.instance.markLearned(sign);
      Timer(const Duration(milliseconds: 1200), () {
        if (mounted) _answer(true);
      });
    }
  }

  void _finish() {
    final correct = _results.where((r) => r).length;
    final percent = (correct * 100 / _results.length).round();
    final review = widget.type == QuizType.review;
    if (review) UserData.instance.recordReview(correct: correct);
    final newBest = !review && UserData.instance.recordScore(QuizScreen.quizId(widget.type, widget.mode), percent);
    Sfx.play(percent >= 50 ? Sound.complete : Sound.wrong);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => QuizResultScreen(
          type: widget.type,
          mode: widget.mode,
          questions: _questions,
          results: List.of(_results),
          newBest: newBest,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _camera?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.type) {
      QuizType.picture => 'Picture quiz · ${widget.mode?.title ?? 'All'}',
      QuizType.camera => 'Camera quiz · ${widget.mode!.title}',
      QuizType.review => 'Review',
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : _questions.isEmpty
          ? const _NothingToAsk()
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: _index / _questions.length,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text('${_index + 1} / ${_questions.length}'),
                    ],
                  ),
                ),
                Expanded(
                  child: widget.type != QuizType.camera
                      ? _PictureQuestion(
                          key: ValueKey(_index),
                          sign: _current,
                          options: _optionsFor(_current),
                          onAnswered: _answer,
                        )
                      : _buildCameraQuestion(context),
                ),
              ],
            ),
    );
  }

  /// Correct answer + 3 wrong ones from the same category (harder than mixing
  /// letters with words).
  List<Sign> _optionsFor(Sign sign) {
    final wrong = _pool.where((s) => s.mode == sign.mode && s.key != sign.key).toList()
      ..shuffle(Random(sign.key.hashCode + _index));
    return [sign, ...wrong.take(3)]..shuffle(Random(sign.key.hashCode + _index));
  }

  Widget _buildCameraQuestion(BuildContext context) {
    final theme = Theme.of(context);
    final sign = _current;
    final camera = _camera!;
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: camera),
        BlocProvider.value(value: camera.frames),
      ],
      child: BlocListener<RecognitionCubit, RecognitionState>(
        listenWhen: (p, c) => c.stableSign != null && p.stableSign != c.stableSign,
        listener: (context, state) => _onCameraSign(state.stableSign!),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Sign this:', style: theme.textTheme.bodyMedium),
                        Text(sign.label, style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold)),
                        Text(sign.english, style: theme.textTheme.titleMedium),
                      ],
                    ),
                  ),
                  if (_showHint)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SignImage(sign, width: 96, height: 72, fit: BoxFit.cover),
                    )
                  else
                    TextButton.icon(
                      icon: const Icon(Icons.lightbulb_outline),
                      label: const Text('Hint'),
                      onPressed: () => setState(() => _showHint = true),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Expanded(child: RecognitionCamera()),
            BlocSelector<RecognitionCubit, RecognitionState, String?>(
              selector: (s) => s.stableLabel,
              builder: (context, seen) {
                return Card(
                  margin: const EdgeInsets.all(12),
                  color: _cameraSolved ? Colors.green.shade100 : null,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _cameraSolved
                                ? 'Correct! ✓'
                                : seen == null
                                ? 'Show the sign to the camera…'
                                : 'I see "$seen" — keep trying',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: _cameraSolved ? Colors.green.shade900 : null,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _cameraSolved
                              ? null
                              : () {
                                  Sfx.play(Sound.wrong);
                                  _answer(false);
                                },
                          child: const Text('Skip'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Review with nothing due (e.g. finished on another phone meanwhile).
class _NothingToAsk extends StatelessWidget {
  const _NothingToAsk();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Mascot(size: 120),
            const SizedBox(height: 12),
            Text('All caught up!', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text('Nothing to review right now. Learn new signs and they\'ll come back here.',
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK')),
          ],
        ),
      ),
    );
  }
}

class _PictureQuestion extends StatefulWidget {
  const _PictureQuestion({super.key, required this.sign, required this.options, required this.onAnswered});

  final Sign sign;
  final List<Sign> options;
  final ValueChanged<bool> onAnswered;

  @override
  State<_PictureQuestion> createState() => _PictureQuestionState();
}

class _PictureQuestionState extends State<_PictureQuestion> {
  Sign? _picked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('What does this sign mean?', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        // Keep the answers visible without scrolling.
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.32),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radius),
            child: SignImage(widget.sign, fit: BoxFit.contain),
          ),
        ),
        const SizedBox(height: 16),
        for (final o in widget.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _OptionButton(
              text: '${o.label} — ${o.english}',
              state: _picked == null
                  ? _OptionState.idle
                  : o == widget.sign
                  ? _OptionState.correct
                  : o == _picked
                  ? _OptionState.wrong
                  : _OptionState.idle,
              onTap: _picked != null
                  ? null
                  : () {
                      Sfx.play(o == widget.sign ? Sound.correct : Sound.wrong);
                      setState(() => _picked = o);
                    },
            ),
          ),
        if (_picked != null) ...[
          const SizedBox(height: 8),
          FilledButton(onPressed: () => widget.onAnswered(_picked == widget.sign), child: const Text('Next')),
        ],
      ],
    );
  }
}

enum _OptionState { idle, correct, wrong }

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.text, required this.state, required this.onTap});

  final String text;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (Color? bg, IconData? icon) = switch (state) {
      _OptionState.correct => (Colors.green.shade100, Icons.check_circle),
      _OptionState.wrong => (Colors.red.shade100, Icons.cancel),
      _OptionState.idle => (null, null),
    };
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: bg != null ? Colors.black87 : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        alignment: Alignment.centerLeft,
      ),
      onPressed: onTap ?? () {},
      child: Row(
        children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16))),
          if (icon != null) Icon(icon, color: state == _OptionState.correct ? Colors.green : Colors.red),
        ],
      ),
    );
  }
}

class QuizResultScreen extends StatelessWidget {
  const QuizResultScreen({
    super.key,
    required this.type,
    required this.mode,
    required this.questions,
    required this.results,
    required this.newBest,
  });

  final QuizType type;
  final SignMode? mode;
  final List<Sign> questions;
  final List<bool> results;
  final bool newBest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final correct = results.where((r) => r).length;
    final percent = (correct * 100 / results.length).round();
    return Scaffold(
      appBar: AppBar(title: const Text('Quiz result')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Mascot(
              size: 130,
              mood: percent == 100
                  ? MascotMood.proud
                  : percent >= 80
                  ? MascotMood.happy
                  : percent >= 50
                  ? MascotMood.idle
                  : MascotMood.oops,
              celebrateOnStart: percent >= 80,
            ),
          ),
          Center(
            child: Text(
              percent == 100
                  ? 'Perfect! Bimo is so proud 🎉'
                  : percent >= 80
                  ? 'Hebat! Great job!'
                  : percent >= 50
                  ? 'Not bad — keep practising!'
                  : "Don't give up, try again!",
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text('$percent%', style: theme.textTheme.displayLarge?.copyWith(fontWeight: FontWeight.bold)),
          ),
          Center(child: Text('$correct of ${results.length} correct', style: theme.textTheme.titleMedium)),
          XpChip(type == QuizType.review ? UserData.reviewXp(correct) : UserData.quizXp(percent)),
          if (newBest)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Center(
                child: Chip(
                  avatar: Icon(Icons.emoji_events, color: Colors.amber),
                  label: Text('New best score!'),
                ),
              ),
            ),
          const SizedBox(height: 24),
          for (var i = 0; i < questions.length; i++)
            ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SignImage(questions[i], width: 56, height: 42, fit: BoxFit.cover),
              ),
              title: Text(questions[i].label),
              subtitle: Text(questions[i].english),
              trailing: Icon(
                results[i] ? Icons.check_circle : Icons.cancel,
                color: results[i] ? Colors.green : Colors.red,
              ),
            ),
          const SizedBox(height: 16),
          if (type != QuizType.review)
            FilledButton(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => QuizScreen(type: type, mode: mode),
                ),
              ),
              child: const Text('Try again'),
            ),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
        ],
      ),
    );
  }
}
