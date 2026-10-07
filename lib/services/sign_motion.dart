import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One frame of a recorded sign: 13 upper-body points and up to two hands
/// of 21 points, in units of shoulder width, centred between the shoulders.
class MotionPose {
  const MotionPose(this.body, this.left, this.right);

  /// nose, left/right eye, left/right ear, mouth corners, left/right
  /// shoulder, left/right elbow, left/right wrist (MediaPipe pose subset).
  final List<Offset> body;
  final List<Offset>? left;
  final List<Offset>? right;
}

/// A word signed by a real person from the BIM-SIGN Pose dataset, exported by
/// ml/scripts/bimsign_motion_pictures.py to assets/signs/motion/. Shown as an
/// animated figure for words without a photo.
class SignMotion {
  SignMotion._(this.fps, this.frames);

  final int fps;
  final List<MotionPose> frames;

  static final _cache = <String, Future<SignMotion?>>{};
  static final _loaded = <String, SignMotion?>{};

  static String assetFor(String label) => 'assets/signs/motion/${label.toLowerCase().replaceAll(' ', '_')}.json';

  /// The recording for a word label, or null if there is none.
  static Future<SignMotion?> load(String label) => _cache[label] ??= _load(label).then((m) => _loaded[label] = m);

  /// True once [load] has finished for [label] (the result may be null).
  static bool isLoaded(String label) => _loaded.containsKey(label);

  /// The result of a finished [load].
  static SignMotion? loaded(String label) => _loaded[label];

  static Future<SignMotion?> _load(String label) async {
    try {
      final j = jsonDecode(await rootBundle.loadString(assetFor(label))) as Map<String, dynamic>;
      List<Offset>? points(Object? v) {
        if (v == null) return null;
        final n = (v as List).cast<num>();
        return [for (var i = 0; i + 1 < n.length; i += 2) Offset(n[i] / 100, n[i + 1] / 100)];
      }

      final body = j['body'] as List;
      final left = j['left'] as List;
      final right = j['right'] as List;
      return SignMotion._(
        j['fps'] as int,
        fillHandGaps([
          for (var t = 0; t < body.length; t++) MotionPose(points(body[t])!, points(left[t]), points(right[t])),
        ]),
      );
    } catch (_) {
      return null; // no recording for this word
    }
  }

  // Body points of the wrists (see MotionPose.body).
  static const _leftWrist = 11, _rightWrist = 12;

  /// Fills frames where the hand tracker lost a hand, so it doesn't blink out
  /// mid-sign. In a gap the hand follows the body's wrist (tracked in every
  /// frame) and its shape blends from the last hand seen to the next one.
  /// Before the first and after the last detection the nearest hand is held
  /// at the wrist. A hand never seen in the recording stays missing.
  @visibleForTesting
  static List<MotionPose> fillHandGaps(List<MotionPose> frames) {
    List<List<Offset>?> fill(List<List<Offset>?> hands, int wrist) {
      final seen = [
        for (var i = 0; i < hands.length; i++)
          if (hands[i] != null) i,
      ];
      if (seen.isEmpty) return hands;
      // A hand placed at frame t: its shape relative to its own wrist point,
      // moved to where the body's wrist is at t (plus the usual offset).
      List<Offset> place(int t, List<Offset> shape, Offset offset) {
        final anchor = frames[t].body[wrist] + offset;
        return [for (final p in shape) anchor + (p - shape[0])];
      }

      Offset offsetAt(int i) => hands[i]![0] - frames[i].body[wrist];
      final out = [...hands];
      for (var t = 0; t < hands.length; t++) {
        if (hands[t] != null) continue;
        final before = seen.lastWhere((i) => i < t, orElse: () => -1);
        final after = seen.firstWhere((i) => i > t, orElse: () => -1);
        if (before < 0 || after < 0) {
          final near = before < 0 ? after : before;
          out[t] = place(t, hands[near]!, offsetAt(near));
          continue;
        }
        final a = hands[before]!, b = hands[after]!;
        final k = (t - before) / (after - before);
        final shape = [for (var i = 0; i < a.length; i++) Offset.lerp(a[i] - a[0], b[i] - b[0], k)!];
        out[t] = place(t, shape, Offset.lerp(offsetAt(before), offsetAt(after), k)!);
      }
      return out;
    }

    final left = fill([for (final f in frames) f.left], _leftWrist);
    final right = fill([for (final f in frames) f.right], _rightWrist);
    return [for (var t = 0; t < frames.length; t++) MotionPose(frames[t].body, left[t], right[t])];
  }

  /// The pose [seconds] into the sign, blended between the two recorded
  /// frames around it, so playback is smooth on screens faster than [fps].
  /// Holds the last frame after the end.
  MotionPose poseAt(double seconds) {
    final f = (seconds * fps).clamp(0, frames.length - 1).toDouble();
    final i = f.floor();
    final k = f - i;
    if (k == 0 || i + 1 >= frames.length) return frames[i];
    final a = frames[i], b = frames[i + 1];
    List<Offset>? hand(List<Offset>? p, List<Offset>? q) {
      if (p == null || q == null) return k < 0.5 ? p : q;
      return [for (var j = 0; j < p.length; j++) Offset.lerp(p[j], q[j], k)!];
    }

    return MotionPose(hand(a.body, b.body)!, hand(a.left, b.left), hand(a.right, b.right));
  }

  Duration get duration => Duration(milliseconds: frames.length * 1000 ~/ fps);

  /// A frame in the middle of the signing, for still thumbnails.
  MotionPose get keyFrame {
    final withHands = [
      for (final f in frames)
        if (f.left != null || f.right != null) f,
    ];
    return withHands.isEmpty ? frames[frames.length ~/ 2] : withHands[withHands.length ~/ 2];
  }
}
