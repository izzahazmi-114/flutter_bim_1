import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/hand_tracker.dart';

/// Native camera preview (CameraX + MediaPipe, see HandCameraView.kt) with the
/// detected hand skeleton drawn on top.
class HandCameraView extends StatelessWidget {
  const HandCameraView({super.key, required this.frontCamera, this.frame});

  final bool frontCamera;
  final HandFrame? frame;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const Center(child: Text('Camera recognition is only available on Android for now.'));
    }
    // The preview uses FIT_CENTER with the same aspect ratio as the analysed
    // image, so landmark coordinates map 1:1 onto this box.
    final aspect = frame != null ? frame!.width / frame!.height : 3 / 4;
    return AspectRatio(
      aspectRatio: aspect,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AndroidView(
            key: ValueKey(frontCamera),
            viewType: 'bim/camera_view',
            creationParams: {'front': frontCamera},
            creationParamsCodec: const StandardMessageCodec(),
          ),
          CustomPaint(painter: HandOverlayPainter(frame, Theme.of(context).colorScheme.primary)),
        ],
      ),
    );
  }
}

class HandOverlayPainter extends CustomPainter {
  HandOverlayPainter(this.frame, this.color);

  final HandFrame? frame;
  final Color color;

  // MediaPipe hand skeleton.
  static const _bones = [
    [0, 1], [1, 2], [2, 3], [3, 4], //
    [0, 5], [5, 6], [6, 7], [7, 8], //
    [5, 9], [9, 10], [10, 11], [11, 12], //
    [9, 13], [13, 14], [14, 15], [15, 16], //
    [13, 17], [0, 17], [17, 18], [18, 19], [19, 20],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final f = frame;
    if (f == null) return;
    final primary = f.primaryHand;
    for (final hand in f.hands) {
      final c = identical(hand, primary) ? color : Colors.white54;
      final line = Paint()
        ..color = c
        ..strokeWidth = 3;
      final dot = Paint()..color = Colors.white;
      Offset pt(int j) {
        final x = hand.landmarks[j * 3];
        // Front camera preview is mirrored; the analysed image is not.
        return Offset((f.frontCamera ? 1 - x : x) * size.width, hand.landmarks[j * 3 + 1] * size.height);
      }

      for (final b in _bones) {
        canvas.drawLine(pt(b[0]), pt(b[1]), line);
      }
      for (var j = 0; j < 21; j++) {
        canvas.drawCircle(pt(j), 4, dot);
      }
    }
  }

  @override
  bool shouldRepaint(HandOverlayPainter old) => old.frame != frame || old.color != color;
}
