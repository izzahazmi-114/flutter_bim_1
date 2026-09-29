import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../cubits/frame_cubit.dart';
import '../../cubits/recognition_cubit.dart';
import '../../models/sign.dart';
import '../../widgets/recognition_camera.dart';

enum _Phase { idle, countdown, recording, review, uploading }

/// Records hand landmarks for one sign and uploads them to the
/// `training_samples` table (supabase/002_training_samples.sql), for
/// ml/scripts/fetch_app_samples.py + train.py.
class RecordSamplesScreen extends StatefulWidget {
  const RecordSamplesScreen({super.key});

  @override
  State<RecordSamplesScreen> createState() => _RecordSamplesScreenState();
}

class _RecordSamplesScreenState extends State<RecordSamplesScreen> {
  static const _target = 300;

  /// Minimum time between samples, so consecutive samples differ a little.
  static const _interval = Duration(milliseconds: 100);
  static const _uploadBatch = 100;

  final _cubit = RecognitionCubit();
  final _signer = TextEditingController();
  final _samples = <Map<String, dynamic>>[];
  late final StreamSubscription<FrameState> _frames;

  List<Sign>? _signs;
  Sign? _sign;
  _Phase _phase = _Phase.idle;
  int _countdown = 0;
  Timer? _timer;
  DateTime _lastSample = DateTime(0);
  String? _message;

  @override
  void initState() {
    super.initState();
    _cubit.start();
    _frames = _cubit.frames.stream.listen(_onFrame);
    _loadSigns();
  }

  /// All signs, including drafts (admins can read unpublished rows).
  Future<void> _loadSigns() async {
    try {
      final rows = await Supabase.instance.client.from('signs').select().order('sort_order', ascending: true);
      final signs = [for (final r in rows) Sign.fromRow(r)];
      mergeSort(signs, compare: (a, b) => a.mode.index - b.mode.index);
      if (mounted) setState(() => _signs = signs);
    } catch (e) {
      if (mounted) setState(() => _message = 'Could not load signs: $e');
    }
  }

  void _start() {
    if (_sign == null || _signer.text.trim().isEmpty) {
      setState(() => _message = 'Choose a sign and enter the signer name first.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _message = null;
      _phase = _Phase.countdown;
      _countdown = 3;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() {
        if (--_countdown == 0) {
          t.cancel();
          _phase = _Phase.recording;
        }
      });
    });
  }

  void _stop() {
    _timer?.cancel();
    setState(() => _phase = _samples.isEmpty ? _Phase.idle : _Phase.review);
  }

  void _onFrame(FrameState s) {
    if (_phase != _Phase.recording) return;
    final frame = s.frame;
    final hand = frame?.primaryHand;
    final now = DateTime.now();
    if (frame == null || hand == null || now.difference(_lastSample) < _interval) return;
    _lastSample = now;
    final sign = _sign!;
    _samples.add({
      'category': sign.mode.name,
      'label': sign.label,
      'signer': _signer.text.trim(),
      'width': frame.width,
      'height': frame.height,
      'handedness': hand.handedness,
      'score': hand.score,
      'landmarks': [for (final v in hand.landmarks) double.parse(v.toStringAsFixed(5))],
    });
    setState(() {
      if (_samples.length >= _target) _phase = _Phase.review;
    });
  }

  Future<void> _upload() async {
    setState(() {
      _phase = _Phase.uploading;
      _message = null;
    });
    final total = _samples.length;
    final label = _sign!.label;
    try {
      while (_samples.isNotEmpty) {
        final batch = _samples.take(_uploadBatch).toList();
        await Supabase.instance.client.from('training_samples').insert(batch);
        _samples.removeRange(0, batch.length);
        if (mounted) setState(() {});
      }
      _message = 'Uploaded $total samples for $label.';
      _phase = _Phase.idle;
    } catch (e) {
      // Keep what's left so the admin can retry.
      _message = 'Upload failed (${_samples.length} left): $e';
      _phase = _Phase.review;
    }
    if (mounted) setState(() {});
  }

  void _discard() => setState(() {
        _samples.clear();
        _phase = _Phase.idle;
      });

  @override
  void dispose() {
    _timer?.cancel();
    _frames.cancel();
    _cubit.close();
    _signer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final editable = _phase == _Phase.idle;
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _cubit),
        BlocProvider.value(value: _cubit.frames),
      ],
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Record samples'),
          actions: [
            IconButton(
              tooltip: 'Switch camera',
              icon: const Icon(Icons.cameraswitch_outlined),
              onPressed: editable ? _cubit.switchCamera : null,
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<Sign>(
                      initialValue: _sign,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Sign', border: OutlineInputBorder()),
                      items: [
                        for (final s in _signs ?? const <Sign>[])
                          DropdownMenuItem(value: s, child: Text('${s.mode.title}: ${s.label} (${s.english})')),
                      ],
                      onChanged: editable ? (s) => setState(() => _sign = s) : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _signer,
                      enabled: editable,
                      decoration: const InputDecoration(labelText: 'Signer name', border: OutlineInputBorder()),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  const RecognitionCamera(),
                  if (_phase == _Phase.countdown)
                    Center(
                      child: Text(
                        '$_countdown',
                        style: theme.textTheme.displayLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
            ),
            Card(
              margin: const EdgeInsets.all(12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LinearProgressIndicator(
                      value: _samples.length / _target,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 8),
                    Text(switch (_phase) {
                      _Phase.recording =>
                        '${_samples.length} / $_target — move your hand slightly, change distance and angle',
                      _Phase.review => '${_samples.length} samples ready to upload',
                      _Phase.uploading => 'Uploading… ${_samples.length} left',
                      _ => _message ?? 'Hold the sign in front of the camera, then press Start.',
                    }),
                    if (_message != null && _phase == _Phase.review)
                      Text(_message!, style: TextStyle(color: theme.colorScheme.error)),
                    const SizedBox(height: 12),
                    switch (_phase) {
                      _Phase.idle => FilledButton.icon(
                          icon: const Icon(Icons.fiber_manual_record),
                          label: const Text('Start'),
                          onPressed: _signs == null ? null : _start,
                        ),
                      _Phase.countdown || _Phase.recording => FilledButton.icon(
                          icon: const Icon(Icons.stop),
                          label: const Text('Stop'),
                          onPressed: _stop,
                        ),
                      _Phase.review => Row(
                          children: [
                            Expanded(child: OutlinedButton(onPressed: _discard, child: const Text('Discard'))),
                            const SizedBox(width: 12),
                            Expanded(child: FilledButton(onPressed: _upload, child: const Text('Upload'))),
                          ],
                        ),
                      _Phase.uploading => const FilledButton(onPressed: null, child: Text('Uploading…')),
                    },
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
