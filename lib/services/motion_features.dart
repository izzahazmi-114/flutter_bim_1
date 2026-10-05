import 'dart:math' as math;
import 'dart:typed_data';

/// Input size of the moving-word model (ml/scripts/train_motion.py).
const motionFrames = 32;
const _hand = 63;
const _perHand = 1 + _hand + 2;
const motionFeatures = 2 * _perHand;

/// One camera frame for the motion model: two hand tracks, each 21 raw
/// landmarks [x0, y0, z0, ...] in [0, 1] image coordinates, or null if that
/// hand isn't visible.
typedef MotionFrame = (Float32List?, Float32List?);

/// Turns a clip of hand frames into the (T x F) model input.
///
/// MUST stay identical to `clip_features()` in ml/scripts/train_motion.py
/// (test/motion_features_test.dart checks it against fixtures from there):
///   1. drop leading/trailing frames with no hand
///   2. dominant hand = track present in more frames (tie: wrist travels further)
///   3. resample to [motionFrames] frames by nearest index
///   4. per frame, dominant then other hand: present, handshape (63),
///      position (dominant: wrist minus its mean; other: wrist minus the
///      dominant wrist), positions divided by the dominant hand's median size
/// Returns null if no hand is ever seen.
Float32List? motionClipFeatures(List<MotionFrame> clip, double aspect) {
  bool has(MotionFrame f, int h) => (h == 0 ? f.$1 : f.$2) != null;
  Float32List? get(MotionFrame f, int h) => h == 0 ? f.$1 : f.$2;

  var first = clip.indexWhere((f) => has(f, 0) || has(f, 1));
  if (first < 0) return null;
  final last = clip.lastIndexWhere((f) => has(f, 0) || has(f, 1));
  final frames = clip.sublist(first, last + 1);

  (double, double) wrist(Float32List p) => (p[0] * aspect, p[1]);

  final counts = [0, 1].map((h) => frames.where((f) => has(f, h)).length).toList();
  int dom;
  if (counts[0] != counts[1]) {
    dom = counts[0] > counts[1] ? 0 : 1;
  } else {
    double travel(int h) {
      var sum = 0.0;
      (double, double)? prev;
      for (final f in frames) {
        final p = get(f, h);
        if (p == null) continue;
        final w = wrist(p);
        if (prev != null) sum += _hypot(w.$1 - prev.$1, w.$2 - prev.$2);
        prev = w;
      }
      return sum;
    }

    dom = travel(0) >= travel(1) ? 0 : 1;
  }
  final other = 1 - dom;

  // Nearest-index resampling, rounding half to even like numpy.round.
  final n = frames.length;
  final picked = [
    for (var t = 0; t < motionFrames; t++) frames[_roundHalfEven(motionFrames == 1 ? 0 : t * (n - 1) / (motionFrames - 1))],
  ];

  final shapes = List.generate(motionFrames, (_) => <Float32List?>[null, null]);
  final sizes = <double>[];
  for (var t = 0; t < motionFrames; t++) {
    for (final (slot, h) in [(0, dom), (1, other)]) {
      final p = get(picked[t], h);
      if (p == null) continue;
      final (shape, size) = _normalizeHand(p, aspect);
      shapes[t][slot] = shape;
      if (slot == 0) sizes.add(size);
    }
  }
  var ref = _median(sizes);
  if (ref <= 0) ref = 1;

  var mx = 0.0, my = 0.0, mc = 0;
  for (final f in picked) {
    final p = get(f, dom);
    if (p == null) continue;
    final w = wrist(p);
    mx += w.$1;
    my += w.$2;
    mc++;
  }
  if (mc > 0) {
    mx /= mc;
    my /= mc;
  }

  final out = Float32List(motionFrames * motionFeatures);
  for (var t = 0; t < motionFrames; t++) {
    final d = get(picked[t], dom);
    final o = get(picked[t], other);
    var base = t * motionFeatures;
    for (final (slot, p) in [(0, d), (1, o)]) {
      if (p != null) {
        out[base] = 1;
        out.setRange(base + 1, base + 1 + _hand, shapes[t][slot]!);
        double px = 0, py = 0;
        final w = wrist(p);
        if (slot == 0) {
          px = w.$1 - mx;
          py = w.$2 - my;
        } else if (d != null) {
          final dw = wrist(d);
          px = w.$1 - dw.$1;
          py = w.$2 - dw.$2;
        }
        out[base + 1 + _hand] = px / ref;
        out[base + 2 + _hand] = py / ref;
      }
      base += _perHand;
    }
  }
  return out;
}

/// Same steps as normalizeLandmarks (landmark_normalizer.dart), also
/// returning the hand size used for scaling.
(Float32List, double) _normalizeHand(Float32List raw, double aspect) {
  final wx = raw[0] * aspect, wy = raw[1], wz = raw[2] * aspect;
  final out = Float32List(_hand);
  var scale = 0.0;
  for (var j = 0; j < 21; j++) {
    final x = raw[j * 3] * aspect - wx;
    final y = raw[j * 3 + 1] - wy;
    final z = raw[j * 3 + 2] * aspect - wz;
    out[j * 3] = x;
    out[j * 3 + 1] = y;
    out[j * 3 + 2] = z;
    scale = math.max(scale, _hypot(x, y));
  }
  if (scale > 0) {
    for (var i = 0; i < out.length; i++) {
      out[i] /= scale;
    }
  }
  return (out, scale);
}

double _hypot(double x, double y) => math.sqrt(x * x + y * y);

int _roundHalfEven(double v) {
  final f = v.floorToDouble();
  final diff = v - f;
  if ((diff - 0.5).abs() < 1e-9) return f.toInt().isEven ? f.toInt() : f.toInt() + 1;
  return v.round();
}

double _median(List<double> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
}
