import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sign.dart';
import '../services/duel_service.dart';
import '../services/sfx.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../widgets/duel_widgets.dart';
import '../widgets/sign_image.dart';
import 'duel_result_screen.dart';

/// Plays a duel's ten questions: see a sign, pick its meaning before the
/// time runs out. Saves the result, then shows the [DuelResultScreen].
class DuelPlayScreen extends StatefulWidget {
  const DuelPlayScreen({super.key, required this.duel});

  final Duel duel;

  @override
  State<DuelPlayScreen> createState() => _DuelPlayScreenState();
}

enum _Phase { loading, countdown, question, answered, saving, failed }

class _DuelPlayScreenState extends State<DuelPlayScreen> with SingleTickerProviderStateMixin {
  late final _timer = AnimationController(vsync: this, duration: DuelService.questionTime);
  final _clock = Stopwatch();

  Map<String, Sign> _signs = {};
  _Phase _phase = _Phase.loading;
  int _countdown = 3;
  int _index = 0;
  String? _chosen;
  final _answers = <DuelAnswer>[];

  List<DuelQuestion> get _questions => widget.duel.questions;
  DuelQuestion get _q => _questions[_index];

  @override
  void initState() {
    super.initState();
    _timer.addStatusListener((s) {
      if (s == AnimationStatus.completed && _phase == _Phase.question) _answer(null);
    });
    _load();
  }

  Future<void> _load() async {
    final all = await SignRepository.instance.all();
    if (!mounted) return;
    final signs = {for (final s in all) s.key: s};
    for (final q in _questions) {
      final s = signs[q.answer];
      if (s != null && s.hasImage) precacheImage(s.imageProvider, context);
    }
    setState(() => _signs = signs);
    for (var i = 3; i > 0; i--) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.countdown;
        _countdown = i;
      });
      await Future<void>.delayed(const Duration(milliseconds: 750));
    }
    if (mounted) _ask();
  }

  @override
  void dispose() {
    _timer.dispose();
    super.dispose();
  }

  void _ask() {
    setState(() {
      _phase = _Phase.question;
      _chosen = null;
    });
    _clock.start();
    _timer.forward(from: 0);
  }

  void _answer(String? key) {
    if (_phase != _Phase.question) return;
    _timer.stop();
    _clock.stop();
    final right = key == _q.answer;
    final left = DuelService.questionTime * (1 - _timer.value);
    final points = DuelService.points(correct: right, left: left);
    _answers.add(DuelAnswer(chosen: key, points: points));
    right ? Sfx.play(Sound.correct) : Sfx.play(Sound.wrong);
    if (!right) HapticFeedback.mediumImpact();
    setState(() {
      _chosen = key;
      _phase = _Phase.answered;
    });
    Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      if (_index + 1 < _questions.length) {
        setState(() => _index++);
        _ask();
      } else {
        _save();
      }
    });
  }

  Future<void> _save() async {
    setState(() => _phase = _Phase.saving);
    try {
      await DuelService.submit(widget.duel.id, answers: _answers, timeMs: _clock.elapsedMilliseconds);
      UserData.instance.recordDuel(correct: _answers.where((a) => a.points > 0).length);
      Sfx.play(Sound.complete);
      if (!mounted) return;
      Navigator.of(context)
          .pushReplacement(MaterialPageRoute(builder: (_) => DuelResultScreen(duelId: widget.duel.id)));
    } catch (_) {
      if (mounted) setState(() => _phase = _Phase.failed);
    }
  }

  /// Leaving early counts the rest as unanswered, so it can't be replayed.
  Future<void> _leave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave the duel?'),
        content: const Text('Questions you haven\'t answered will score 0.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep playing')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Leave')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _timer.stop();
    _clock.stop();
    while (_answers.length < _questions.length) {
      _answers.add(const DuelAnswer(chosen: null, points: 0));
    }
    try {
      await DuelService.submit(widget.duel.id, answers: _answers, timeMs: _clock.elapsedMilliseconds);
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  int get _score => _answers.fold(0, (a, b) => a + b.points);

  @override
  Widget build(BuildContext context) {
    final playing = _phase == _Phase.question || _phase == _Phase.answered || _phase == _Phase.countdown;
    return PopScope(
      canPop: !playing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('⚔️ Friend Duel')),
        body: SafeArea(
          child: switch (_phase) {
            _Phase.loading => const Center(child: CircularProgressIndicator()),
            _Phase.countdown => _countdownView(),
            _Phase.saving => const Center(child: CircularProgressIndicator()),
            _Phase.failed => _failedView(),
            _ => _questionView(context),
          },
        ),
      ),
    );
  }

  Widget _countdownView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${DuelService.questionCount} questions · be quick!',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          TweenAnimationBuilder<double>(
            key: ValueKey(_countdown),
            tween: Tween(begin: 1.8, end: 1),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutBack,
            builder: (context, s, child) => Transform.scale(scale: s, child: child),
            child: ShaderMask(
              shaderCallback: (r) => duelGradient.createShader(r),
              child: Text(
                '$_countdown',
                style: const TextStyle(color: Colors.white, fontSize: 110, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _failedView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('📡', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 8),
            const Text(
              'Could not save your score.\nCheck your internet connection.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: _save, icon: const Icon(Icons.refresh), label: const Text('Try again')),
          ],
        ),
      ),
    );
  }

  Widget _questionView(BuildContext context) {
    final theme = Theme.of(context);
    final answer = _signs[_q.answer];
    final size = MediaQuery.sizeOf(context);
    final picture = (size.height * 0.32).clamp(160.0, size.width - 64);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: _ProgressDots(total: _questions.length, answers: _answers, current: _index),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(gradient: duelGradient, borderRadius: BorderRadius.circular(999)),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: _score.toDouble()),
                duration: const Duration(milliseconds: 500),
                builder: (context, v, _) => Text(
                  '⭐ ${v.round()}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Center(
          child: SizedBox(
            width: picture + 24,
            height: picture + 24,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Time ring around the picture.
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _timer,
                    builder: (context, _) {
                      final left = 1 - _timer.value;
                      return CircularProgressIndicator(
                        value: _phase == _Phase.question ? left : 0,
                        strokeWidth: 7,
                        strokeCap: StrokeCap.round,
                        color: left < 0.3 ? duelRed : duelPurple,
                        backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      );
                    },
                  ),
                ),
                TweenAnimationBuilder<double>(
                  key: ValueKey(_index),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutBack,
                  builder: (context, t, child) => Transform.scale(scale: 0.6 + 0.4 * t, child: child),
                  child: Container(
                    width: picture - 8,
                    height: picture - 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: [BoxShadow(color: duelPurple.withValues(alpha: 0.25), blurRadius: 16)],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: answer == null ? const SizedBox() : SignImage(answer, fit: BoxFit.cover),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'What does this sign mean?',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.4,
          children: [
            for (final (i, key) in _q.options.indexed)
              _OptionButton(
                key: ValueKey('$_index-$key'),
                index: i,
                text: _signs[key] == null ? key.split(':').last : duelMeaning(_signs[key]!),
                state: _phase != _Phase.answered
                    ? _OptionState.idle
                    : key == _q.answer
                    ? _OptionState.right
                    : key == _chosen
                    ? _OptionState.wrong
                    : _OptionState.faded,
                points: _phase == _Phase.answered && key == _q.answer && key == _chosen ? _answers.last.points : null,
                onTap: () => _answer(key),
              ),
          ],
        ),
        if (_phase == _Phase.answered && _chosen == null)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              '⏰ Time\'s up!',
              textAlign: TextAlign.center,
              style: TextStyle(color: duelRed, fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ),
      ],
    );
  }
}

/// One dot per question: green right, red wrong, outlined for the current one.
class _ProgressDots extends StatelessWidget {
  const _ProgressDots({required this.total, required this.answers, required this.current});

  final int total;
  final List<DuelAnswer> answers;
  final int current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        for (var i = 0; i < total; i++)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: i == current ? 10 : 8,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: i < answers.length
                    ? (answers[i].points > 0 ? const Color(0xFF22C55E) : duelRed)
                    : i == current
                    ? duelPurple
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
      ],
    );
  }
}

enum _OptionState { idle, right, wrong, faded }

/// An answer button. Slides in, then turns green or red (and shakes) once answered.
class _OptionButton extends StatelessWidget {
  const _OptionButton({
    super.key,
    required this.index,
    required this.text,
    required this.state,
    required this.points,
    required this.onTap,
  });

  final int index;
  final String text;
  final _OptionState state;
  final int? points;
  final VoidCallback onTap;

  static const _colors = [Color(0xFFF43F5E), Color(0xFF3B82F6), Color(0xFFF59E0B), Color(0xFF10B981)];

  @override
  Widget build(BuildContext context) {
    final base = _colors[index % _colors.length];
    final (bg, fg) = switch (state) {
      _OptionState.idle => (base, Colors.white),
      _OptionState.right => (const Color(0xFF22C55E), Colors.white),
      _OptionState.wrong => (duelRed, Colors.white),
      _OptionState.faded => (base.withValues(alpha: 0.25), Colors.white70),
    };
    final delay = 80 * index;
    Widget button = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        boxShadow: state == _OptionState.faded
            ? null
            : [BoxShadow(color: bg.withValues(alpha: 0.45), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: state == _OptionState.idle ? onTap : null,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: TextStyle(color: fg, fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              if (state == _OptionState.right || state == _OptionState.wrong)
                Positioned(
                  right: 8,
                  top: 6,
                  child: Icon(
                    state == _OptionState.right ? Icons.check_circle_rounded : Icons.cancel_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (state == _OptionState.wrong) {
      button = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 400),
        builder: (context, t, child) =>
            Transform.translate(offset: Offset(sin(t * pi * 6) * 8 * (1 - t), 0), child: child),
        child: button,
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: delay + 300),
      curve: Interval(delay / (delay + 300), 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(offset: Offset(0, 20 * (1 - t)), child: child),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: button),
          if (points != null)
            Positioned(
              top: -16,
              left: 0,
              right: 0,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.elasticOut,
                builder: (context, t, child) => Transform.scale(scale: t, child: child),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      '+$points',
                      style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w900),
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
