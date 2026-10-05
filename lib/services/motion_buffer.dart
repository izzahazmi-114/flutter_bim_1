import 'dart:collection';
import 'dart:typed_data';

import 'hand_tracker.dart';
import 'motion_features.dart';

/// Keeps the last [window] of camera frames for the moving-word model.
///
/// The camera reports up to two hands per frame in no fixed order, so each
/// hand is matched to the track whose wrist was closest in the previous
/// frame. That gives two steady tracks, like the left/right hands in the
/// training data (which hand is "dominant" is decided per clip, so it
/// doesn't matter which track is which).
class MotionBuffer {
  MotionBuffer({this.window = const Duration(milliseconds: 2200)});

  final Duration window;

  final _frames = Queue<(DateTime, MotionFrame)>();
  final _last = <(double, double)?>[null, null];
  double _aspect = 4 / 3;

  /// width / height of the camera image.
  double get aspect => _aspect;

  void add(HandFrame f, [DateTime? now]) {
    now ??= DateTime.now();
    _aspect = f.width / f.height;
    final hands = f.hands.take(2).map((h) => h.landmarks).toList();
    final slots = <Float32List?>[null, null];

    double dist((double, double)? a, Float32List h) {
      if (a == null) return 0.5; // free track: medium cost
      final dx = (a.$1 - h[0]) * _aspect, dy = a.$2 - h[1];
      return dx * dx + dy * dy;
    }

    if (hands.length == 1) {
      final h = hands.first;
      slots[dist(_last[0], h) <= dist(_last[1], h) ? 0 : 1] = h;
    } else if (hands.length == 2) {
      final keep = dist(_last[0], hands[0]) + dist(_last[1], hands[1]);
      final swap = dist(_last[0], hands[1]) + dist(_last[1], hands[0]);
      slots[0] = keep <= swap ? hands[0] : hands[1];
      slots[1] = keep <= swap ? hands[1] : hands[0];
    }
    for (var i = 0; i < 2; i++) {
      final h = slots[i];
      if (h != null) _last[i] = (h[0], h[1]);
    }

    _frames.addLast((now, (slots[0], slots[1])));
    while (_frames.isNotEmpty && now.difference(_frames.first.$1) > window) {
      _frames.removeFirst();
    }
  }

  /// Share of buffered frames with at least one hand.
  double get handCoverage {
    if (_frames.isEmpty) return 0;
    return _frames.where((f) => f.$2.$1 != null || f.$2.$2 != null).length / _frames.length;
  }

  /// How long the buffer reaches back.
  Duration get span => _frames.isEmpty ? Duration.zero : _frames.last.$1.difference(_frames.first.$1);

  /// Model input for the buffered clip, or null if no hand was seen.
  Float32List? features() => motionClipFeatures([for (final f in _frames) f.$2], _aspect);

  void clear() {
    _frames.clear();
    _last[0] = _last[1] = null;
  }
}
