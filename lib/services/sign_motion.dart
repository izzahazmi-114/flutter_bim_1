import 'dart:convert';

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
  static Future<SignMotion?> load(String label) =>
      _cache[label] ??= _load(label).then((m) => _loaded[label] = m);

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
      return SignMotion._(j['fps'] as int, [
        for (var t = 0; t < body.length; t++) MotionPose(points(body[t])!, points(left[t]), points(right[t])),
      ]);
    } catch (_) {
      return null; // no recording for this word
    }
  }

  Duration get duration => Duration(milliseconds: frames.length * 1000 ~/ fps);

  /// A frame in the middle of the signing, for still thumbnails.
  MotionPose get keyFrame {
    final withHands = [for (final f in frames) if (f.left != null || f.right != null) f];
    return withHands.isEmpty ? frames[frames.length ~/ 2] : withHands[withHands.length ~/ 2];
  }
}
