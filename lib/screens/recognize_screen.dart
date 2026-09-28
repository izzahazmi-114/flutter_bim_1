import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/hand_tracker.dart';
import '../services/landmark_normalizer.dart';
import '../services/prediction_smoother.dart';
import '../services/sign_classifier.dart';
import '../services/sign_repository.dart';
import '../services/speech.dart';
import '../widgets/hand_camera_view.dart';

/// Real-time MSL recognition. With [target] set it becomes a practice screen
/// that tells the user when they sign that target correctly.
class RecognizeScreen extends StatefulWidget {
  const RecognizeScreen({super.key, this.initialMode = SignMode.alphabet, this.target});

  final SignMode initialMode;
  final Sign? target;

  @override
  State<RecognizeScreen> createState() => _RecognizeScreenState();
}

class _RecognizeScreenState extends State<RecognizeScreen> {
  late SignMode _mode = widget.target?.mode ?? widget.initialMode;
  bool _frontCamera = true;
  PermissionStatus? _permission;

  final _classifiers = <SignMode, SignClassifier>{};
  final _smoother = PredictionSmoother();
  StreamSubscription<HandFrame>? _sub;

  HandFrame? _frame;
  Prediction? _stable;
  Sign? _stableSign;
  String _text = '';

  DateTime? _lastFrameAt;
  double _fps = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final status = await Permission.camera.request();
    if (!mounted) return;
    setState(() => _permission = status);
    if (!status.isGranted) return;
    await _classifierFor(_mode);
    _sub = HandTracker.frames.listen(_onFrame);
  }

  Future<SignClassifier> _classifierFor(SignMode mode) async =>
      _classifiers[mode] ??= await SignClassifier.load(mode);

  void _onFrame(HandFrame frame) {
    final classifier = _classifiers[_mode];
    final hand = frame.primaryHand;
    Prediction? raw;
    if (classifier != null && hand != null) {
      raw = classifier.predict(normalizeLandmarks(hand.landmarks, frame.width, frame.height));
    }
    final stable = _smoother.add(raw);

    final now = DateTime.now();
    if (_lastFrameAt != null) {
      final dt = now.difference(_lastFrameAt!).inMicroseconds / 1e6;
      if (dt > 0) _fps = _fps * 0.9 + (1 / dt) * 0.1;
    }
    _lastFrameAt = now;

    if (stable?.label != _stable?.label) _lookupSign(stable);
    setState(() {
      _frame = frame;
      _stable = stable;
    });
  }

  Future<void> _lookupSign(Prediction? p) async {
    final sign = p == null ? null : await SignRepository.instance.find(_mode, p.label);
    if (mounted && _stable?.label == p?.label) setState(() => _stableSign = sign);
  }

  Future<void> _setMode(SignMode mode) async {
    await _classifierFor(mode);
    _smoother.reset();
    setState(() {
      _mode = mode;
      _stable = null;
      _stableSign = null;
    });
  }

  void _append() {
    final s = _stable;
    if (s == null) return;
    setState(() {
      final joiner = _text.isEmpty || _mode == SignMode.alphabet ? '' : ' ';
      _text = '$_text$joiner${_stableSign?.malay ?? s.label}';
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    for (final c in _classifiers.values) {
      c.close();
    }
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
            onPressed: () => setState(() {
              _frontCamera = !_frontCamera;
              _frame = null;
              _smoother.reset();
            }),
          ),
        ],
      ),
      body: _permission == null
          ? const Center(child: CircularProgressIndicator())
          : !_permission!.isGranted
              ? _PermissionMessage(onRetry: _init)
              : Column(
                  children: [
                    if (target == null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: SegmentedButton<SignMode>(
                          segments: [
                            for (final m in SignMode.values) ButtonSegment(value: m, label: Text(m.title)),
                          ],
                          selected: {_mode},
                          onSelectionChanged: (s) => _setMode(s.first),
                        ),
                      ),
                    Expanded(
                      child: Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: HandCameraView(frontCamera: _frontCamera, frame: _frame),
                        ),
                      ),
                    ),
                    _ResultPanel(
                      frame: _frame,
                      stable: _stable,
                      sign: _stableSign,
                      fps: _fps,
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

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.frame,
    required this.stable,
    required this.sign,
    required this.fps,
    required this.target,
    required this.text,
    required this.onAppend,
    required this.onBackspace,
    required this.onClear,
  });

  final HandFrame? frame;
  final Prediction? stable;
  final Sign? sign;
  final double fps;
  final Sign? target;
  final String? text;
  final VoidCallback onAppend;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
      headline = stable!.label;
      subtitle = sign == null ? '' : '${sign!.malay} · ${sign!.english}';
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
                      Text(headline, style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold)),
                      Text(correct ? 'Correct! ✓' : subtitle, style: theme.textTheme.bodyLarge),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Speak',
                  iconSize: 28,
                  icon: const Icon(Icons.volume_up),
                  onPressed: stable == null ? null : () => Speech.instance.speak(sign?.spoken ?? stable!.label),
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
              LinearProgressIndicator(value: stable!.confidence, borderRadius: BorderRadius.circular(4)),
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
                'Hand tracking ${frame!.inferenceMs} ms · ${fps.toStringAsFixed(0)} FPS',
                style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor),
              ),
          ],
        ),
      ),
    );
  }
}

class _PermissionMessage extends StatelessWidget {
  const _PermissionMessage({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography_outlined, size: 48),
            const SizedBox(height: 12),
            const Text('Camera permission is needed to recognise signs.', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Allow camera')),
            TextButton(onPressed: openAppSettings, child: const Text('Open settings')),
          ],
        ),
      ),
    );
  }
}
