import 'dart:math';

import 'package:flutter/material.dart';

import '../models/learning_path.dart';
import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sign_repository.dart';
import '../services/user_data.dart';
import '../theme/learn_style.dart';
import '../widgets/glow_button.dart';
import '../widgets/mascot.dart';
import '../widgets/sign_image.dart';
import 'lesson_screen.dart';
import 'placement_screen.dart';
import 'quiz_screen.dart';

const _gold = Color(0xFFF59E0B);

/// A unit's colour: its category's, or its topic's for words.
Color unitColor(PathUnit unit) =>
    unit.mode == SignMode.word ? LearnStyle.topic(unit.title).color : LearnStyle.of(unit.mode).color;

String unitEmoji(PathUnit unit) =>
    unit.mode == SignMode.word ? LearnStyle.topic(unit.title).emoji : LearnStyle.of(unit.mode).emoji;

/// Opens a path step: its lesson, or its checkpoint quiz.
Future<void> openPathStep(BuildContext context, PathUnit unit, PathStep step) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => step.isCheckpoint
        ? QuizScreen(type: QuizType.picture, mode: unit.mode, signs: step.signs, checkpoint: step.id)
        : LessonScreen(mode: unit.mode, signs: step.signs, title: '${unit.title} · ${step.title}'),
  ),
);

/// The lessons as a winding path of steps, unit by unit, each unit ending
/// with a checkpoint. Done steps are coloured, the current one bounces with
/// Bimo beside it, later ones are locked.
class LearningPathScreen extends StatefulWidget {
  const LearningPathScreen({super.key});

  @override
  State<LearningPathScreen> createState() => _LearningPathScreenState();
}

class _LearningPathScreenState extends State<LearningPathScreen> {
  final _signs = SignRepository.instance.all();
  final _currentKey = GlobalKey();
  bool _scrolled = false;

  void _scrollToCurrent({bool animate = true}) {
    final ctx = _currentKey.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.45,
      duration: animate ? const Duration(milliseconds: 500) : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _placement() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlacementScreen()));
    _scrolled = false;
  }

  void _showStep(PathUnit unit, PathStep step, {required bool locked}) {
    final data = UserData.instance;
    final done = data.isStepDone(step);
    final color = unitColor(unit);
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                unit.title.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(color: color, fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 12),
              ),
              Text(
                step.isCheckpoint ? '🏆 Checkpoint' : step.title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                step.isCheckpoint
                    ? 'A quiz on all ${step.signs.length} signs of this unit. '
                          'Score ${UserData.checkpointPass}% to pass and get +${UserData.checkpointXp} XP.'
                    : 'Learn these ${step.signs.length} signs.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in step.signs.take(step.isCheckpoint ? 12 : 8))
                    _Thumb(sign: s, learned: data.isLearned(s)),
                  if (step.isCheckpoint && step.signs.length > 12)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text('+${step.signs.length - 12} more', style: theme.textTheme.bodySmall),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (locked)
                FilledButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.lock_rounded),
                  label: const Text('Finish the steps before this one'),
                )
              else
                GlowButton(
                  colors: [color, Color.lerp(color, Colors.black, 0.25)!],
                  label: step.isCheckpoint
                      ? (done ? 'Retake checkpoint' : 'Start checkpoint')
                      : (done ? 'Practise again' : 'Start lesson'),
                  icon: step.isCheckpoint ? Icons.emoji_events_rounded : Icons.play_arrow_rounded,
                  onPressed: () {
                    Navigator.of(sheet).pop();
                    openPathStep(context, unit, step).then((_) => _scrolled = false);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🗺️ Learning path'),
        actions: [IconButton(tooltip: 'Placement quiz', icon: const Icon(Icons.school_rounded), onPressed: _placement)],
      ),
      body: FutureBuilder<List<Sign>>(
        future: _signs,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final units = LearningPath.build(snap.data!);
          return ListenableBuilder(listenable: UserData.instance, builder: (context, _) => _path(context, units));
        },
      ),
    );
  }

  Widget _path(BuildContext context, List<PathUnit> units) {
    final data = UserData.instance;
    final steps = [for (final u in units) ...u.steps];
    final current = data.currentStep(steps);
    final doneCount = steps.where(data.isStepDone).length;
    if (!_scrolled) {
      _scrolled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent(animate: false));
    }
    var index = 0;
    final children = <Widget>[
      _Summary(
        units: units,
        steps: steps,
        current: current,
        done: doneCount,
        onContinue: current < steps.length ? _scrollToCurrent : null,
        onPlacement: data.learned.isEmpty ? _placement : null,
      ),
    ];
    for (final (u, unit) in units.indexed) {
      children.add(_UnitBanner(unit: unit, number: u + 1, done: unit.steps.where(data.isStepDone).length));
      for (final step in unit.steps) {
        final i = index++;
        final isCurrent = i == current;
        final done = data.isStepDone(step);
        children.add(
          _StepRow(
            key: isCurrent ? _currentKey : null,
            index: i,
            step: step,
            color: unitColor(unit),
            state: done
                ? _StepState.done
                : isCurrent
                ? _StepState.current
                : _StepState.locked,
            showBimo: isCurrent,
            onTap: () => _showStep(unit, step, locked: !done && i > current),
          ),
        );
      }
    }
    if (current >= steps.length) {
      children.add(
        const Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            children: [
              Mascot(size: 120, mood: MascotMood.proud, celebrateOnStart: true),
              Text(
                'You finished the whole path! 🎉',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(padding: const EdgeInsets.only(bottom: 48), children: children);
  }
}

enum _StepState { done, current, locked }

/// Where you are: next step, overall progress, and a way to skip ahead.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.units,
    required this.steps,
    required this.current,
    required this.done,
    required this.onContinue,
    required this.onPlacement,
  });

  final List<PathUnit> units;
  final List<PathStep> steps;
  final int current;
  final int done;
  final VoidCallback? onContinue;
  final VoidCallback? onPlacement;

  @override
  Widget build(BuildContext context) {
    final next = current < steps.length ? steps[current] : null;
    final unit = next == null ? null : units.firstWhere((u) => u.steps.contains(next));
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFF2563EB)]),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            next == null
                ? 'Path complete!'
                : 'Next: ${unit!.title} · ${next.isCheckpoint ? '🏆 Checkpoint' : next.title}',
            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: steps.isEmpty ? 0 : done / steps.length,
                    minHeight: 10,
                    color: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$done / ${steps.length} steps',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (onContinue != null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF7C3AED),
                  ),
                  onPressed: onContinue,
                  icon: const Icon(Icons.my_location_rounded, size: 18),
                  label: const Text('Where am I?'),
                ),
              if (onPlacement != null)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white70),
                  ),
                  onPressed: onPlacement,
                  icon: const Icon(Icons.fast_forward_rounded, size: 18),
                  label: const Text('Know some? Skip ahead'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UnitBanner extends StatelessWidget {
  const _UnitBanner({required this.unit, required this.number, required this.done});

  final PathUnit unit;
  final int number;
  final int done;

  @override
  Widget build(BuildContext context) {
    final color = unitColor(unit);
    final complete = done == unit.steps.length;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.2)!]),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Color.lerp(color, Colors.black, 0.35)!, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'UNIT $number',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  unit.title,
                  style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                ),
                Text(
                  '${unit.signs.length} signs · ${complete ? 'complete ✓' : '$done of ${unit.steps.length} steps'}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                ),
              ],
            ),
          ),
          Text(unitEmoji(unit).isEmpty ? '✨' : unitEmoji(unit), style: const TextStyle(fontSize: 34)),
        ],
      ),
    );
  }
}

/// One step on the winding path, with Bimo beside the current one.
class _StepRow extends StatelessWidget {
  const _StepRow({
    super.key,
    required this.index,
    required this.step,
    required this.color,
    required this.state,
    required this.showBimo,
    required this.onTap,
  });

  final int index;
  final PathStep step;
  final Color color;
  final _StepState state;
  final bool showBimo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Winds left and right like a trail.
    final x = sin(index * pi / 3.2) * 0.55;
    return SizedBox(
      height: state == _StepState.current ? 176 : 124,
      child: Stack(
        children: [
          if (showBimo)
            Align(
              alignment: Alignment(x > 0 ? -0.8 : 0.8, 0.3),
              child: const Mascot(size: 80, mood: MascotMood.happy),
            ),
          Align(
            alignment: Alignment(x, 1),
            child: _StepNode(step: step, color: color, state: state, onTap: onTap),
          ),
        ],
      ),
    );
  }
}

class _StepNode extends StatefulWidget {
  const _StepNode({required this.step, required this.color, required this.state, required this.onTap});

  final PathStep step;
  final Color color;
  final _StepState state;
  final VoidCallback onTap;

  @override
  State<_StepNode> createState() => _StepNodeState();
}

class _StepNodeState extends State<_StepNode> with SingleTickerProviderStateMixin {
  late final _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_StepNode old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final bounce = widget.state == _StepState.current && !MediaQuery.disableAnimationsOf(context);
    if (bounce && !_bounce.isAnimating) _bounce.repeat(reverse: true);
    if (!bounce && _bounce.isAnimating) _bounce.stop();
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final step = widget.step;
    final state = widget.state;
    final current = state == _StepState.current;
    final locked = state == _StepState.locked;
    final face = locked
        ? scheme.surfaceContainerHighest
        : step.isCheckpoint && state == _StepState.done
        ? _gold
        : widget.color;
    final edge = locked ? scheme.outlineVariant : Color.lerp(face, Colors.black, 0.3)!;
    final size = current ? 84.0 : 72.0;
    final icon = locked
        ? Icon(
            step.isCheckpoint ? Icons.emoji_events_rounded : Icons.lock_rounded,
            color: scheme.onSurfaceVariant,
            size: 30,
          )
        : step.isCheckpoint
        ? const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 38)
        : state == _StepState.done
        ? const Icon(Icons.check_rounded, color: Colors.white, size: 40)
        : const Icon(Icons.star_rounded, color: Colors.white, size: 40);
    // The whole step is tappable: bubble, button and label.
    return GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (current)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: widget.color, width: 2),
              ),
              child: Text(
                step.isCheckpoint ? 'CHECKPOINT' : 'START',
                style: TextStyle(color: widget.color, fontWeight: FontWeight.w900, letterSpacing: 1),
              ),
            ),
          AnimatedBuilder(
            animation: _bounce,
            builder: (context, child) =>
                Transform.translate(offset: Offset(0, -6 * Curves.easeInOut.transform(_bounce.value)), child: child),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: face,
                // A solid darker edge underneath: the 3D button look.
                boxShadow: [
                  BoxShadow(color: edge, offset: const Offset(0, 6)),
                  if (current) BoxShadow(color: widget.color.withValues(alpha: 0.35), blurRadius: 18, spreadRadius: 4),
                ],
              ),
              child: Center(child: icon),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            step.isCheckpoint ? 'Checkpoint' : step.title,
            maxLines: 1,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: locked ? scheme.onSurfaceVariant : scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.sign, required this.learned});

  final Sign sign;
  final bool learned;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(width: 52, height: 52, child: SignImage(sign, fit: BoxFit.cover, decodeWidth: 52)),
              ),
              if (learned)
                const Positioned(
                  right: -4,
                  top: -4,
                  child: CircleAvatar(
                    radius: 10,
                    backgroundColor: Color(0xFF22C55E),
                    child: Icon(Icons.check_rounded, size: 14, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            sign.mode == SignMode.word ? sign.malay : sign.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
