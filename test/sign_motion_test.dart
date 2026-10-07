import 'dart:convert';
import 'dart:io';

import 'package:bim_app/services/sign_motion.dart';
import 'package:flutter_test/flutter_test.dart';

/// 13 body points with the wrists (11, 12) at [lw] and [rw].
List<Offset> _body(Offset lw, Offset rw) => [for (var i = 0; i < 11; i++) Offset.zero, lw, rw];

/// A 21-point hand with its wrist at [at], spread by [spread] (its "shape").
List<Offset> _hand(Offset at, double spread) => [for (var i = 0; i < 21; i++) at + Offset(spread * i, -i.toDouble())];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('fillHandGaps', () {
    test('a gap is filled: following the wrist, shape blending', () {
      // The left wrist moves right 10 per frame; the hand is lost in frames 1–3.
      final frames = [
        for (var t = 0; t < 5; t++)
          MotionPose(
            _body(Offset(t * 10, 0), const Offset(0, 50)),
            t == 0 ? _hand(const Offset(1, 0), 1) : (t == 4 ? _hand(const Offset(41, 0), 3) : null),
            null,
          ),
      ];
      final filled = SignMotion.fillHandGaps(frames);
      for (var t = 0; t < 5; t++) {
        expect(filled[t].left, isNotNull, reason: 'frame $t');
      }
      // Frame 2 is half-way: wrist at x=20 plus the 1-unit offset, spread 2.
      final mid = filled[2].left!;
      expect(mid[0].dx, closeTo(21, 1e-9));
      expect(mid[1].dx - mid[0].dx, closeTo(2, 1e-9));
      // Detected frames are untouched.
      expect(filled[0].left, frames[0].left);
      expect(filled[4].left, frames[4].left);
    });

    test('before the first and after the last detection, the nearest hand is held at the wrist', () {
      final frames = [
        for (var t = 0; t < 4; t++)
          MotionPose(_body(Offset(t * 10, 0), Offset.zero), t == 1 ? _hand(const Offset(12, 0), 2) : null, null),
      ];
      final filled = SignMotion.fillHandGaps(frames);
      expect(filled[0].left![0], const Offset(2, 0)); // wrist 0 + offset 2
      expect(filled[3].left![0], const Offset(32, 0));
      expect(filled[3].left![1] - filled[3].left![0], const Offset(2, -1)); // same shape
    });

    test('a hand never seen stays missing', () {
      final frames = [
        for (var t = 0; t < 3; t++) MotionPose(_body(Offset.zero, Offset.zero), _hand(Offset.zero, 1), null),
      ];
      expect(SignMotion.fillHandGaps(frames).every((f) => f.right == null), isTrue);
    });
  });

  test('poseAt blends between recorded frames and holds the last one', () async {
    final motion = (await SignMotion.load('MAKAN'))!;
    final a = motion.frames[3], b = motion.frames[4];
    final mid = motion.poseAt(3.5 / motion.fps);
    expect(mid.body[11].dx, closeTo((a.body[11].dx + b.body[11].dx) / 2, 1e-9));
    expect(motion.poseAt(3 / motion.fps), same(a));
    expect(motion.poseAt(999), same(motion.frames.last));
  });

  test('recordings are at the original 30 fps', () async {
    expect((await SignMotion.load('MAKAN'))!.fps, 30);
  });

  test('no recording loses a hand mid-sign any more', () async {
    final files = Directory('assets/signs/motion').listSync().whereType<File>().where((f) => f.path.endsWith('.json'));
    expect(files, isNotEmpty);
    for (final file in files) {
      final label = file.uri.pathSegments.last.replaceAll('.json', '').replaceAll('_', ' ').toUpperCase();
      final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final motion = (await SignMotion.load(label))!;
      for (final side in ['left', 'right']) {
        final everSeen = (raw[side] as List).any((h) => h != null);
        for (final (t, f) in motion.frames.indexed) {
          final hand = side == 'left' ? f.left : f.right;
          expect(hand != null, everSeen, reason: '$label $side frame $t');
        }
      }
    }
  });
}
