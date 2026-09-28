import 'dart:typed_data';

import 'package:bim_app/services/landmark_normalizer.dart';
import 'package:bim_app/services/prediction_smoother.dart';
import 'package:bim_app/services/sign_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizer puts wrist at origin and scales hand to size 1', () {
    final raw = Float32List(63);
    for (var j = 0; j < 21; j++) {
      raw[j * 3] = 0.5 + j * 0.01;
      raw[j * 3 + 1] = 0.5 - j * 0.02;
    }
    final f = normalizeLandmarks(raw, 480, 640);
    expect(f[0], 0);
    expect(f[1], 0);
    var maxDist = 0.0;
    for (var j = 0; j < 21; j++) {
      final d = f[j * 3] * f[j * 3] + f[j * 3 + 1] * f[j * 3 + 1];
      if (d > maxDist) maxDist = d;
    }
    expect(maxDist, closeTo(1, 1e-5));
  });

  test('smoother only reports a label after enough confident votes', () {
    final s = PredictionSmoother(window: 5, minVotes: 3);
    expect(s.add(const Prediction('A', 0.9)), isNull);
    expect(s.add(const Prediction('A', 0.9)), isNull);
    expect(s.add(const Prediction('A', 0.9))?.label, 'A');
    s.reset();
    expect(s.add(const Prediction('B', 0.3)), isNull);
  });
}
