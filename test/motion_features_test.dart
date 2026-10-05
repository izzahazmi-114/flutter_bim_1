import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bim_app/services/hand_tracker.dart';
import 'package:bim_app/services/motion_buffer.dart';
import 'package:bim_app/services/motion_features.dart';
import 'package:flutter_test/flutter_test.dart';

/// The moving-word model only works if the app builds its input exactly like
/// ml/scripts/train_motion.py. The fixtures are real dataset clips with the
/// features Python computed for them (written by train_motion.py).
void main() {
  final fixtures = jsonDecode(File('test/fixtures/motion_features.json').readAsStringSync()) as Map<String, dynamic>;

  test('fixture shape matches the app', () {
    expect(fixtures['T'], motionFrames);
    expect(fixtures['features'], motionFeatures);
  });

  for (final c in fixtures['cases'] as List<dynamic>) {
    test('features match Python: ${c['name']}', () {
      final frames = [
        for (final f in c['frames'] as List<dynamic>)
          (
            f[0] == null ? null : Float32List.fromList((f[0] as List).cast<num>().map((v) => v.toDouble()).toList()),
            f[1] == null ? null : Float32List.fromList((f[1] as List).cast<num>().map((v) => v.toDouble()).toList()),
          ),
      ];
      final got = motionClipFeatures(frames, (c['aspect'] as num).toDouble())!;
      final want = (c['expected'] as List).cast<num>();
      expect(got.length, want.length);
      for (var i = 0; i < want.length; i++) {
        expect(got[i], closeTo(want[i].toDouble(), 2e-4), reason: 'value $i (frame ${i ~/ motionFeatures})');
      }
    });
  }

  test('no hands gives no features', () {
    expect(motionClipFeatures([(null, null), (null, null)], 1.5), isNull);
  });

  test('buffer keeps hands on steady tracks when they swap order', () {
    Float32List hand(double x) => Float32List.fromList([for (var j = 0; j < 21; j++) ...[x, 0.5, 0]]);
    HandFrame frame(List<double> xs) => HandFrame(
      width: 640,
      height: 480,
      hands: [for (final x in xs) Hand(hand(x), '', 1)],
      frontCamera: false,
      inferenceMs: 0,
    );
    final buffer = MotionBuffer();
    final t0 = DateTime(2026);
    buffer.add(frame([0.2, 0.8]), t0);
    // Same hands, reported the other way round, moved a little.
    buffer.add(frame([0.79, 0.21]), t0.add(const Duration(milliseconds: 33)));
    buffer.add(frame([0.22]), t0.add(const Duration(milliseconds: 66)));
    final f = buffer.features()!;
    expect(f.length, motionFrames * motionFeatures);
    expect(buffer.handCoverage, 1);
    expect(buffer.span, const Duration(milliseconds: 66));
    // Correct tracks: the dominant hand barely moves (x 0.20 → 0.21 → 0.22).
    // Mixed-up tracks would make it jump across the image.
    for (var t = 0; t < motionFrames; t++) {
      expect(f[t * motionFeatures + 64].abs(), lessThan(0.05));
    }
  });
}
