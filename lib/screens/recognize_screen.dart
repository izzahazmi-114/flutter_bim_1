import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubits/frame_cubit.dart';
import '../cubits/recognition_cubit.dart';
import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/app_settings.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../theme/app_theme.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_card.dart';
import '../widgets/sign_image.dart';

/// Real-time MSL recognition. With [target] set it becomes a practice screen
/// that tells the user when they sign that target correctly (and marks it as
/// learned).
class RecognizeScreen extends StatefulWidget {
  const RecognizeScreen({super.key, this.initialMode = SignMode.alphabet, this.target});

  final SignMode initialMode;
  final Sign? target;

  @override
  State<RecognizeScreen> createState() => _RecognizeScreenState();
}

class _RecognizeScreenState extends State<RecognizeScreen> {
  late final _cubit = RecognitionCubit(mode: widget.target?.mode ?? widget.initialMode);
  String _text = '';

  @override
  void initState() {
    super.initState();
    _cubit.start();
  }

  void _onStable(Sign sign) {
    final target = widget.target;
    if (target != null) {
      if (sign.key == target.key) UserData.instance.markLearned(sign);
    } else if (AppSettings.instance.saveHistory) {
      UserData.instance.addHistory(sign, _cubit.frames.state.confidence ?? 0);
    }
  }

  void _append() {
    final state = _cubit.state;
    final label = state.stableLabel;
    if (label == null) return;
    setState(() {
      final joiner = _text.isEmpty || state.mode == SignMode.alphabet ? '' : ' ';
      _text = '$_text$joiner${state.stableSign?.malay ?? label}';
    });
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.target;
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _cubit),
        BlocProvider.value(value: _cubit.frames),
      ],
      child: BlocListener<RecognitionCubit, RecognitionState>(
        listenWhen: (p, c) => c.stableSign != null && p.stableSign != c.stableSign,
        listener: (context, state) => _onStable(state.stableSign!),
        child: _buildScaffold(target),
      ),
    );
  }

  Widget _buildScaffold(Sign? target) {
    return Scaffold(
      appBar: AppBar(
        title: Text(target == null ? 'Recognize' : 'Practise: ${target.label}'),
        actions: [
          IconButton(
            tooltip: 'Switch camera',
            icon: const Icon(Icons.cameraswitch_outlined),
            onPressed: _cubit.switchCamera,
          ),
        ],
      ),
      body: Column(
        children: [
          if (target == null)
            BlocSelector<RecognitionCubit, RecognitionState, SignMode>(
              selector: (s) => s.mode,
              builder: (context, mode) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SegmentedButton<SignMode>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: FeatureColors.of(context).recognize,
                    selectedForegroundColor: Colors.white,
                  ),
                  segments: [for (final m in SignMode.values) ButtonSegment(value: m, label: Text(m.title))],
                  selected: {mode},
                  onSelectionChanged: (s) => _cubit.setMode(s.first),
                ),
              ),
            ),
          if (target != null) _TargetBanner(target: target),
          const Expanded(child: RecognitionCamera()),
          _ResultPanel(
            target: target,
            text: target == null ? _text : null,
            onAppend: _append,
            onBackspace: () => setState(() {
              if (_text.isNotEmpty) _text = _text.substring(0, _text.length - 1);
            }),
            onClear: () => setState(() => _text = ''),
          ),
        ],
      ),
    );
  }
}

class _TargetBanner extends StatelessWidget {
  const _TargetBanner({required this.target});

  final Sign target;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SignImage(target, width: 64, height: 48, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Sign "${target.label}" (${target.english})', style: Theme.of(context).textTheme.titleMedium),
          ),
        ],
      ),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.target,
    required this.text,
    required this.onAppend,
    required this.onBackspace,
    required this.onClear,
  });

  final Sign? target;
  final String? text;
  final VoidCallback onAppend;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Rebuilds only when the stable sign changes or a hand appears/disappears.
    final state = context.watch<RecognitionCubit>().state;
    final hasHand = context.select((FrameCubit c) => c.state.frame?.primaryHand != null);
    final stable = state.stableLabel;
    final sign = state.stableSign;
    final correct = target != null && stable == target!.label;

    final String headline;
    final String subtitle;
    if (!hasHand) {
      headline = '—';
      subtitle = 'Show your hand to the camera';
    } else if (stable == null) {
      headline = '…';
      subtitle = 'Hold the sign steady';
    } else {
      headline = stable;
      subtitle = sign == null ? '' : '${sign.malay} · ${sign.english}';
    }

    final blue = FeatureColors.of(context).recognize;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      color: correct ? FeatureColors.of(context).learnSoft : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headline,
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: correct ? const Color(0xFF0F766E) : blue,
                        ),
                      ),
                      Text(
                        correct ? 'Correct! ✓  Marked as learned' : subtitle,
                        style: theme.textTheme.bodyLarge?.copyWith(color: correct ? const Color(0xFF0F766E) : null),
                      ),
                    ],
                  ),
                ),
                if (sign != null) FavoriteButton(sign: sign),
                IconButton.filledTonal(
                  tooltip: 'Speak',
                  iconSize: 28,
                  icon: const Icon(Icons.volume_up),
                  onPressed: stable == null ? null : () => Speech.instance.speak(sign?.spoken ?? stable),
                ),
                if (text != null)
                  IconButton.filled(
                    tooltip: 'Add to text',
                    iconSize: 28,
                    icon: const Icon(Icons.add),
                    onPressed: stable == null ? null : onAppend,
                  ),
              ],
            ),
            if (stable != null) ...[const SizedBox(height: 8), const _ConfidenceBar()],
            if (text != null) ...[
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      text!.isEmpty ? 'Tap + to build text from signs' : text!,
                      style: text!.isEmpty
                          ? theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor)
                          : theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.backspace_outlined), onPressed: onBackspace),
                  IconButton(icon: const Icon(Icons.clear), onPressed: onClear),
                  IconButton(icon: const Icon(Icons.record_voice_over), onPressed: () => Speech.instance.speak(text!)),
                ],
              ),
            ],
            const _TrackingStats(),
          ],
        ),
      ),
    );
  }
}

/// Per-frame: confidence of the stable prediction.
class _ConfidenceBar extends StatelessWidget {
  const _ConfidenceBar();

  @override
  Widget build(BuildContext context) {
    final confidence = context.select((FrameCubit c) => c.state.confidence);
    return LinearProgressIndicator(value: confidence ?? 0);
  }
}

/// Per-frame: hand-tracking latency and FPS.
class _TrackingStats extends StatelessWidget {
  const _TrackingStats();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = context.watch<FrameCubit>().state;
    final frame = f.frame;
    if (frame == null) return const SizedBox.shrink();
    return Text(
      'Hand tracking ${frame.inferenceMs} ms · ${f.fps.toStringAsFixed(0)} FPS',
      style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor),
    );
  }
}
