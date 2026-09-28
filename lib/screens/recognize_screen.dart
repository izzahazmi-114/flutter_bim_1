import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/app_settings.dart';
import '../services/recognition_controller.dart';
import '../services/speech.dart';
import '../services/user_data.dart';
import '../widgets/recognition_camera.dart';
import '../widgets/sign_card.dart';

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
  late final _controller = RecognitionController(
    mode: widget.target?.mode ?? widget.initialMode,
    onStable: _onStable,
  );
  String _text = '';

  @override
  void initState() {
    super.initState();
    _controller.start();
  }

  void _onStable(Sign? sign, _) {
    if (sign == null) return;
    final target = widget.target;
    if (target != null) {
      if (sign.key == target.key) UserData.instance.markLearned(sign);
    } else if (AppSettings.instance.saveHistory) {
      UserData.instance.addHistory(sign, _controller.stable?.confidence ?? 0);
    }
  }

  void _append() {
    final label = _controller.stable?.label;
    if (label == null) return;
    setState(() {
      final joiner = _text.isEmpty || _controller.mode == SignMode.alphabet ? '' : ' ';
      _text = '$_text$joiner${_controller.stableSign?.malay ?? label}';
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.target;
    return Scaffold(
      appBar: AppBar(
        title: Text(target == null ? 'Recognize' : 'Practise: ${target.label}'),
        actions: [
          IconButton(
            tooltip: 'Switch camera',
            icon: const Icon(Icons.cameraswitch_outlined),
            onPressed: _controller.switchCamera,
          ),
        ],
      ),
      body: Column(
        children: [
          if (target == null)
            ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SegmentedButton<SignMode>(
                  segments: [for (final m in SignMode.values) ButtonSegment(value: m, label: Text(m.title))],
                  selected: {_controller.mode},
                  onSelectionChanged: (s) => _controller.setMode(s.first),
                ),
              ),
            ),
          if (target != null) _TargetBanner(target: target),
          Expanded(child: RecognitionCamera(controller: _controller)),
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => _ResultPanel(
              controller: _controller,
              target: target,
              text: target == null ? _text : null,
              onAppend: _append,
              onBackspace: () => setState(() {
                if (_text.isNotEmpty) _text = _text.substring(0, _text.length - 1);
              }),
              onClear: () => setState(() => _text = ''),
            ),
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
            child: Image.asset(target.image, width: 64, height: 48, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text('Sign "${target.label}" (${target.english})', style: Theme.of(context).textTheme.titleMedium)),
        ],
      ),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.controller,
    required this.target,
    required this.text,
    required this.onAppend,
    required this.onBackspace,
    required this.onClear,
  });

  final RecognitionController controller;
  final Sign? target;
  final String? text;
  final VoidCallback onAppend;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final frame = controller.frame;
    final stable = controller.stable;
    final sign = controller.stableSign;
    final hasHand = frame?.primaryHand != null;
    final correct = target != null && stable?.label == target!.label;

    final String headline;
    final String subtitle;
    if (!hasHand) {
      headline = '—';
      subtitle = 'Show your hand to the camera';
    } else if (stable == null) {
      headline = '…';
      subtitle = 'Hold the sign steady';
    } else {
      headline = stable.label;
      subtitle = sign == null ? '' : '${sign.malay} · ${sign.english}';
    }

    return Card(
      margin: const EdgeInsets.all(12),
      color: correct ? Colors.green.shade100 : null,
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
                          fontWeight: FontWeight.bold,
                          color: correct ? Colors.green.shade900 : null,
                        ),
                      ),
                      Text(
                        correct ? 'Correct! ✓  Marked as learned' : subtitle,
                        style: theme.textTheme.bodyLarge?.copyWith(color: correct ? Colors.green.shade900 : null),
                      ),
                    ],
                  ),
                ),
                if (sign != null) FavoriteButton(sign: sign),
                IconButton.filledTonal(
                  tooltip: 'Speak',
                  iconSize: 28,
                  icon: const Icon(Icons.volume_up),
                  onPressed: stable == null ? null : () => Speech.instance.speak(sign?.spoken ?? stable.label),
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
            if (stable != null) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(value: stable.confidence, borderRadius: BorderRadius.circular(4)),
            ],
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
            if (frame != null)
              Text(
                'Hand tracking ${frame.inferenceMs} ms · ${controller.fps.toStringAsFixed(0)} FPS',
                style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor),
              ),
          ],
        ),
      ),
    );
  }
}
