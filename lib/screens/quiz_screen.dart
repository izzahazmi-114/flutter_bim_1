import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubits/recognition_cubit.dart';
import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../theme/learn_style.dart';
import '../widgets/confetti.dart';
import '../widgets/game_kit.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_image.dart';
import '../widgets/xp_chip.dart';

/// [review] asks the signs due in the review schedule, as picture questions.
enum QuizType { picture, camera, review }

/// Each quiz's look, shared by its card on the Learn tab and its screens.
extension QuizTypeStyle on QuizType {
  String get title => switch (this) {
    QuizType.picture => 'Picture quiz',
    QuizType.camera => 'Camera quiz',
    QuizType.review => 'Review',
  };

  String get emoji => switch (this) {
    QuizType.picture => '🖼️',
    QuizType.camera => '📷',
    QuizType.review => '🔁',
  };

  /// Gradient, light to dark.
  List<Color> get colors => switch (this) {
    QuizType.picture => const [Color(0xFFFACC15), Color(0xFFF97316)],
    QuizType.camera => const [Color(0xFF3B82F6), Color(0xFF8B5CF6)],
    QuizType.review => const [Color(0xFF14B8A6), Color(0xFF0EA5E9)],
  };

  /// For text and outlines: the gradient's darker end.
  Color get accent => colors.last;
}

class QuizScreen extends StatefulWidget {
  /// [mode] null = all categories (not for the camera quiz).
  const QuizScreen({super.key, required this.type, this.mode, this.signs, this.checkpoint})
    : assert(type != QuizType.camera || mode != null);

  final QuizType type;
  final SignMode? mode;

  /// Ask about these signs only (e.g. a learning path unit); wrong answers
  /// still come from all signs of the same kind.
  final List<Sign>? signs;

  /// Learning path checkpoint this quiz is for: passed at
  /// [UserData.checkpointPass]% or more.
  final String? checkpoint;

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
    final only = widget.signs;
    final modes = only?.map((s) => s.mode).toSet();
    final pool = [
      for (final s in all)
        if ((modes != null ? modes.contains(s.mode) : widget.mode == null || s.mode == widget.mode) &&
            // The camera quiz can only ask for signs the model can detect.
            (widget.type == QuizType.picture || s.recognizable))
          s,
    ];
    final asked = only == null ? pool : [for (final s in only) if (pool.any((p) => p.key == s.key)) s];
    final n = widget.type == QuizType.picture ? QuizScreen.pictureQuestions : QuizScreen.cameraQuestions;
    // The picture quiz shows the sign's picture, so skip words without one.
    final questions = [
      for (final s in asked)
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
    final checkpoint = widget.checkpoint;
    // Checkpoints have no best score of their own.
    final newBest =
        !review &&
        checkpoint == null &&
        UserData.instance.recordScore(QuizScreen.quizId(widget.type, widget.mode), percent);
    if (checkpoint != null) UserData.instance.recordCheckpointQuiz(percent);
    final passed = checkpoint != null && percent >= UserData.checkpointPass;
    final firstPass = passed && UserData.instance.passCheckpoint(checkpoint);
    Sfx.play(percent >= 50 ? Sound.complete : Sound.wrong);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => QuizResultScreen(
          type: widget.type,
          mode: widget.mode,
          questions: _questions,
          results: List.of(_results),
          newBest: newBest,
          signs: widget.signs,
          checkpoint: checkpoint,
          firstPass: firstPass,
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
    final type = widget.type;
    final category = switch (type) {
      QuizType.review => null,
      _ => widget.mode?.title ?? 'All signs',
    };
    return Scaffold(
      appBar: AppBar(
        title: Text('${type.emoji} ${type.title}'),
        actions: [
          if (category != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _CategoryChip(mode: widget.mode, label: category),
            ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : _questions.isEmpty
          ? const _NothingToAsk()
          : SafeArea(
              top: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Row(
                      children: [
                        HudPill.text('${_index + 1} / ${_questions.length}', color: type.accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuizProgress(value: _index / _questions.length, colors: type.colors),
                        ),
                        const SizedBox(width: 10),
                        HudPill.text('✅ ${_results.where((r) => r).length}', color: const Color(0xFF16A34A)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: type != QuizType.camera
                        ? _PictureQuestion(
                            key: ValueKey(_index),
                            sign: _current,
                            options: _optionsFor(_current),
                            colors: type.colors,
                            isLast: _isLast,
                            onAnswered: _answer,
                          )
                        : _buildCameraQuestion(context),
                  ),
                ],
              ),
            ),
    );
  }

  /// Whether answering the current question [right] ends the quiz (a missed
  /// review sign is asked again first).
  bool _isLast(bool right) =>
      _index == _questions.length - 1 && (right || widget.type != QuizType.review || _retried.contains(_current.key));

  /// Correct answer + 3 wrong ones from the same category (harder than mixing
  /// letters with words).
  List<Sign> _optionsFor(Sign sign) {
    final wrong = _pool.where((s) => s.mode == sign.mode && s.key != sign.key).toList()
      ..shuffle(Random(sign.key.hashCode + _index));
    return [sign, ...wrong.take(3)]..shuffle(Random(sign.key.hashCode + _index));
  }

  Widget _buildCameraQuestion(BuildContext context) {
    final sign = _current;
    final camera = _camera!;
    final colors = QuizType.camera.colors;
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: camera),
        BlocProvider.value(value: camera.frames),
      ],
      child: BlocListener<RecognitionCubit, RecognitionState>(
        listenWhen: (p, c) => c.stableSign != null && p.stableSign != c.stableSign,
        listener: (context, state) => _onCameraSign(state.stableSign!),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            children: [
              _SignThisCard(
                key: ValueKey(_index),
                sign: sign,
                colors: colors,
                showHint: _showHint,
                onHint: () => setState(() => _showHint = true),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: _cameraSolved ? const [Color(0xFF4ADE80), Color(0xFF16A34A)] : colors,
                    ),
                    borderRadius: BorderRadius.circular(27),
                    boxShadow: [
                      BoxShadow(
                        color: (_cameraSolved ? const Color(0xFF22C55E) : colors.last).withValues(alpha: 0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [const RecognitionCamera(), if (_cameraSolved) const _SolvedOverlay()],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              BlocSelector<RecognitionCubit, RecognitionState, String?>(
                selector: (s) => s.stableLabel,
                builder: (context, seen) => _CameraStatus(
                  solved: _cameraSolved,
                  seen: seen,
                  onSkip: _cameraSolved
                      ? null
                      : () {
                          Sfx.play(Sound.wrong);
                          _answer(false);
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The quiz's category in the app bar.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.mode, required this.label});

  final SignMode? mode;
  final String label;

  @override
  Widget build(BuildContext context) {
    final mode = this.mode;
    final color = mode == null ? const Color(0xFFF59E0B) : LearnStyle.of(mode).color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
      child: Text(
        '${mode == null ? '🌟' : LearnStyle.of(mode).emoji} $label',
        style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
      ),
    );
  }
}

/// A rounded gradient bar that slides to [value].
class _QuizProgress extends StatelessWidget {
  const _QuizProgress({required this.value, required this.colors});

  final double value;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 12,
      decoration: BoxDecoration(color: colors.last.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: max(0.04, v),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: colors),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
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
            const Mascot(size: 120, mood: MascotMood.sleepy),
            const SizedBox(height: 12),
            Text('All caught up!', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            const Text(
              'Nothing to review right now. Learn new signs and they\'ll come back here.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK')),
          ],
        ),
      ),
    );
  }
}

class _PictureQuestion extends StatefulWidget {
  const _PictureQuestion({
    super.key,
    required this.sign,
    required this.options,
    required this.colors,
    required this.isLast,
    required this.onAnswered,
  });

  final Sign sign;
  final List<Sign> options;
  final List<Color> colors;

  /// Whether this answer ends the quiz: the button says "See results".
  final bool Function(bool right) isLast;
  final ValueChanged<bool> onAnswered;

  @override
  State<_PictureQuestion> createState() => _PictureQuestionState();
}

class _PictureQuestionState extends State<_PictureQuestion> {
  Sign? _picked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final picked = _picked;
    final right = picked == widget.sign;
    final last = picked != null && widget.isLast(right);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        // Bimo asks; after answering, Bimo reacts.
        Row(
          children: [
            Mascot(
              key: ValueKey(picked == null ? 'ask' : 'answered'),
              size: 52,
              mood: picked == null
                  ? MascotMood.thinking
                  : right
                  ? MascotMood.happy
                  : MascotMood.oops,
              celebrateOnStart: picked != null && right,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                    topLeft: Radius.circular(4),
                  ),
                ),
                child: Text(
                  picked == null
                      ? 'What does this sign mean?'
                      : right
                      ? 'Betul! That\'s ${widget.sign.label} 🎉'
                      : 'Not quite — it\'s ${widget.sign.label}',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Keep the answers visible without scrolling.
        Center(
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: widget.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(color: widget.colors.last.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 8)),
              ],
            ),
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.3),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SignImage(widget.sign, fit: BoxFit.contain),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        for (final (i, o) in widget.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _OptionTile(
              key: ValueKey('option-${o.key}'),
              letter: 'ABCD'[i],
              sign: o,
              accent: widget.colors.last,
              state: picked == null
                  ? _OptionState.idle
                  : o == widget.sign
                  ? _OptionState.correct
                  : o == picked
                  ? _OptionState.wrong
                  : _OptionState.faded,
              onTap: picked != null
                  ? null
                  : () {
                      Sfx.play(o == widget.sign ? Sound.correct : Sound.wrong);
                      setState(() => _picked = o);
                    },
            ),
          ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: picked == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: GlowButton(
                    colors: right ? const [Color(0xFF4ADE80), Color(0xFF16A34A)] : widget.colors,
                    label: last ? 'See results' : 'Next',
                    icon: last ? Icons.emoji_events_rounded : Icons.arrow_forward_rounded,
                    onPressed: () => widget.onAnswered(right),
                  ),
                ),
        ),
      ],
    );
  }
}

enum _OptionState { idle, correct, wrong, faded }

/// An answer: a letter badge, the sign's label and (if different) meaning.
class _OptionTile extends StatelessWidget {
  const _OptionTile({
    super.key,
    required this.letter,
    required this.sign,
    required this.accent,
    required this.state,
    required this.onTap,
  });

  static const _green = Color(0xFF22C55E);
  static const _red = Color(0xFFEF4444);

  final String letter;
  final Sign sign;
  final Color accent;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mark = switch (state) {
      _OptionState.correct => _green,
      _OptionState.wrong => _red,
      _ => null,
    };
    final showMeaning = sign.english.toLowerCase() != sign.label.toLowerCase();
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: state == _OptionState.faded ? 0.5 : 1,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 200),
        scale: state == _OptionState.correct ? 1.02 : 1,
        child: Material(
          color: mark?.withValues(alpha: 0.12) ?? scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: mark ?? scheme.outlineVariant, width: mark == null ? 1.5 : 2.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: mark ?? accent.withValues(alpha: 0.14), shape: BoxShape.circle),
                    child: mark != null
                        ? Icon(
                            state == _OptionState.correct ? Icons.check_rounded : Icons.close_rounded,
                            color: Colors.white,
                            size: 20,
                          )
                        : Text(
                            letter,
                            style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 15),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sign.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        if (showMeaning)
                          Text(
                            sign.english,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                          ),
                      ],
                    ),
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

/// Camera quiz prompt: the word to sign, and a hint with its picture.
class _SignThisCard extends StatelessWidget {
  const _SignThisCard({
    super.key,
    required this.sign,
    required this.colors,
    required this.showHint,
    required this.onHint,
  });

  final Sign sign;
  final List<Color> colors;
  final bool showHint;
  final VoidCallback onHint;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const GameBubbles(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SIGN THIS',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          sign.label,
                          style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w900),
                        ),
                      ),
                      if (sign.english.toLowerCase() != sign.label.toLowerCase())
                        Text(sign.english, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 15)),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: showHint
                      ? Container(
                          key: const ValueKey('hint'),
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: SignImage(sign, width: 92, height: 72, fit: BoxFit.cover),
                          ),
                        )
                      : Material(
                          key: const ValueKey('button'),
                          color: Colors.white.withValues(alpha: 0.22),
                          shape: const StadiumBorder(),
                          child: InkWell(
                            customBorder: const StadiumBorder(),
                            onTap: onHint,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Text(
                                '💡 Hint',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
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

/// A big green tick over the camera when the sign is right.
class _SolvedOverlay extends StatelessWidget {
  const _SolvedOverlay();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: const Color(0xFF22C55E).withValues(alpha: 0.25),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.4, end: 1),
            duration: const Duration(milliseconds: 400),
            curve: Curves.elasticOut,
            builder: (context, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 16)],
              ),
              child: const Icon(Icons.check_rounded, color: Colors.white, size: 60),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the camera sees, and Skip.
class _CameraStatus extends StatelessWidget {
  const _CameraStatus({required this.solved, required this.seen, required this.onSkip});

  final bool solved;
  final String? seen;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (emoji, text, color) = solved
        ? ('🎉', 'Betul! Correct!', const Color(0xFF16A34A))
        : seen == null
        ? ('👀', 'Show the sign to the camera…', scheme.onSurfaceVariant)
        : ('🤔', 'I see "$seen" — keep trying', const Color(0xFFF97316));
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: solved ? const Color(0xFF22C55E).withValues(alpha: 0.14) : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
          TextButton.icon(
            onPressed: onSkip,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.skip_next_rounded),
            label: const Text('Skip'),
          ),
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
    this.signs,
    this.checkpoint,
    this.firstPass = false,
  });

  final QuizType type;
  final SignMode? mode;
  final List<Sign> questions;
  final List<bool> results;
  final bool newBest;

  /// For "Try again" on a learning path checkpoint.
  final List<Sign>? signs;
  final String? checkpoint;

  /// The checkpoint was passed for the first time just now (bonus XP).
  final bool firstPass;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final correct = results.where((r) => r).length;
    final percent = (correct * 100 / results.length).round();
    final great = percent >= 80;
    return Scaffold(
      appBar: AppBar(title: const Text('Quiz result')),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _ScoreCard(type: type, percent: percent, correct: correct, total: results.length),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GameStat(emoji: '✅', value: '$correct', label: 'right'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GameStat(emoji: '❌', value: '${results.length - correct}', label: 'missed'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GameStat(
                      emoji: mode == null ? type.emoji : LearnStyle.of(mode!).emoji,
                      value: mode?.title ?? (type == QuizType.review ? 'Review' : 'All'),
                      label: 'category',
                    ),
                  ),
                ],
              ),
              if (checkpoint != null) _CheckpointBanner(passed: percent >= UserData.checkpointPass),
              XpChip(
                type == QuizType.review
                    ? UserData.reviewXp(correct)
                    : UserData.quizXp(percent) + (firstPass ? UserData.checkpointXp : 0),
              ),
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
              const SizedBox(height: 20),
              Text('Your answers', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              for (var i = 0; i < questions.length; i++) _AnswerRow(sign: questions[i], right: results[i]),
              const SizedBox(height: 16),
              if (type != QuizType.review) ...[
                GlowButton(
                  colors: type.colors,
                  label: 'Try again',
                  icon: Icons.replay_rounded,
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => QuizScreen(type: type, mode: mode, signs: signs, checkpoint: checkpoint),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ],
          ),
          if (great) const Positioned.fill(child: IgnorePointer(child: Confetti(pieces: 50))),
        ],
      ),
    );
  }
}

/// A learning path checkpoint: passed (next unit open), or the score needed.
class _CheckpointBanner extends StatelessWidget {
  const _CheckpointBanner({required this.passed});

  final bool passed;

  @override
  Widget build(BuildContext context) {
    final color = passed ? const Color(0xFF16A34A) : const Color(0xFFF97316);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Text(passed ? '🏆' : '💪', style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              passed
                  ? 'Checkpoint passed! The next unit on your path is open.'
                  : 'Score ${UserData.checkpointPass}% or more to pass the checkpoint. Practise and try again!',
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bimo, a headline and the percentage counting up, on the quiz's gradient.
class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.type, required this.percent, required this.correct, required this.total});

  final QuizType type;
  final int percent;
  final int correct;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = type.colors;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const GameBubbles(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              children: [
                Mascot(
                  size: 110,
                  mood: percent == 100
                      ? MascotMood.proud
                      : percent >= 80
                      ? MascotMood.happy
                      : percent >= 50
                      ? MascotMood.idle
                      : MascotMood.oops,
                  celebrateOnStart: percent >= 80,
                ),
                const SizedBox(height: 6),
                Text(
                  percent == 100
                      ? 'Perfect! Bimo is so proud 🎉'
                      : percent >= 80
                      ? 'Hebat! Great job!'
                      : percent >= 50
                      ? 'Not bad — keep practising!'
                      : "Don't give up, try again!",
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                ),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: percent.toDouble()),
                  duration: const Duration(milliseconds: 1200),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => Text(
                    '${v.round()}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 56,
                      fontWeight: FontWeight.w900,
                      shadows: [Shadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 3))],
                    ),
                  ),
                ),
                Text(
                  '$correct of $total correct',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One question on the results: its picture, label, meaning and ✓ / ✗.
class _AnswerRow extends StatelessWidget {
  const _AnswerRow({required this.sign, required this.right});

  final Sign sign;
  final bool right;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = right ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SignImage(sign, width: 56, height: 46, fit: BoxFit.cover, decodeWidth: 56),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sign.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                Text(sign.english, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
              ],
            ),
          ),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(right ? Icons.check_rounded : Icons.close_rounded, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }
}
