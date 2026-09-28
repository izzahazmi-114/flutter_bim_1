import 'dart:math' as math;
import 'dart:typed_data';

/// Turns 21 raw MediaPipe landmarks into the 63-value model input.
///
/// MUST stay identical to `normalize()` in ml/scripts/train.py:
///   1. multiply x and z by the image aspect ratio (width / height)
///   2. subtract the wrist (landmark 0)
///   3. divide by the largest 2D distance from the wrist
Float32List normalizeLandmarks(Float32List raw, double width, double height) {
  final aspect = width / height;
  final wx = raw[0] * aspect;
  final wy = raw[1];
  final wz = raw[2] * aspect;

  final out = Float32List(63);
  var scale = 0.0;
  for (var j = 0; j < 21; j++) {
    final x = raw[j * 3] * aspect - wx;
    final y = raw[j * 3 + 1] - wy;
    final z = raw[j * 3 + 2] * aspect - wz;
    out[j * 3] = x;
    out[j * 3 + 1] = y;
    out[j * 3 + 2] = z;
    scale = math.max(scale, math.sqrt(x * x + y * y));
  }
  if (scale > 0) {
    for (var i = 0; i < out.length; i++) {
      out[i] /= scale;
    }
  }
  return out;
}
