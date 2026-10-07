import 'dart:typed_data';

import 'package:flutter/services.dart';

/// One detected hand: 21 landmarks as a flat [x0, y0, z0, x1, ...] list.
/// x/y are normalised to the (upright, un-mirrored) camera image, like in
/// MediaPipe and in the training CSV.
class Hand {
  const Hand(this.landmarks, this.handedness, this.score);

  final Float32List landmarks;
  final String handedness;
  final double score;

  double get x0 => _min(0);
  double get y0 => _min(1);
  double get x1 => _max(0);
  double get y1 => _max(1);

  /// Bounding-box area in normalised image coordinates.
  double get area => (x1 - x0) * (y1 - y0);

  double _min(int axis) {
    var v = double.infinity;
    for (var j = 0; j < 21; j++) {
      final c = landmarks[j * 3 + axis];
      if (c < v) v = c;
    }
    return v;
  }

  double _max(int axis) {
    var v = -double.infinity;
    for (var j = 0; j < 21; j++) {
      final c = landmarks[j * 3 + axis];
      if (c > v) v = c;
    }
    return v;
  }
}

/// One camera frame processed by the native MediaPipe HandLandmarker.
class HandFrame {
  const HandFrame({
    required this.width,
    required this.height,
    required this.hands,
    required this.frontCamera,
    required this.inferenceMs,
  });

  factory HandFrame.fromMap(Map<Object?, Object?> m) {
    final hands = <Hand>[];
    for (final h in (m['hands'] as List<Object?>)) {
      final hm = h as Map<Object?, Object?>;
      hands.add(Hand(
        hm['landmarks'] as Float32List,
        hm['handedness'] as String,
        (hm['score'] as num).toDouble(),
      ));
    }
    return HandFrame(
      width: (m['width'] as num).toDouble(),
      height: (m['height'] as num).toDouble(),
      hands: hands,
      frontCamera: m['front'] as bool,
      inferenceMs: (m['inferenceMs'] as num).toInt(),
    );
  }

  final double width;
  final double height;
  final List<Hand> hands;
  final bool frontCamera;
  final int inferenceMs;

  /// The signing hand: the largest one, same rule as ml/scripts/train.py.
  Hand? get primaryHand {
    Hand? best;
    for (final h in hands) {
      if (best == null || h.area > best.area) best = h;
    }
    return best;
  }
}

/// Stream of hand landmarks from the native camera view
/// (android/app/src/main/kotlin/com/bimapp/msl/HandCameraView.kt and
/// ios/Runner/HandCameraView.swift).
class HandTracker {
  static const _channel = EventChannel('bim/hands');

  static final Stream<HandFrame> frames = _channel
      .receiveBroadcastStream()
      .map((e) => HandFrame.fromMap(e as Map<Object?, Object?>));
}
