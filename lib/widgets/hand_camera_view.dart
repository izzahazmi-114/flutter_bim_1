import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubits/frame_cubit.dart';
import '../services/hand_tracker.dart';

/// Native camera preview (CameraX + MediaPipe, see HandCameraView.kt) with the
/// detected hand skeleton drawn on top. Reads frames from the [FrameCubit] in
/// context; only the overlay repaints per frame, never the platform view.
class HandCameraView extends StatelessWidget {
  const HandCameraView({super.key, required this.frontCamera, this.color});

  final bool frontCamera;

  /// Skeleton colour for the main hand; defaults to the theme's primary.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final platform = defaultTargetPlatform;
    if (kIsWeb || (platform != TargetPlatform.android && platform != TargetPlatform.iOS)) {
      return const Center(child: Text('Camera recognition needs the Android or iOS app.'));
    }
    final color = this.color ?? Theme.of(context).colorScheme.primary;
    // The preview uses FIT_CENTER with the same aspect ratio as the analysed
    // image, so landmark coordinates map 1:1 onto this box.
    return BlocSelector<FrameCubit, FrameState, double>(
      selector: (s) => s.frame != null ? s.frame!.width / s.frame!.height : 3 / 4,
      builder: (context, aspect) => AspectRatio(
        aspectRatio: aspect,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              // Native camera: HandCameraView.kt on Android, HandCameraView.swift on iOS.
              child: platform == TargetPlatform.iOS
                  ? UiKitView(
                      key: ValueKey(frontCamera),
                      viewType: 'bim/camera_view',
                      creationParams: {'front': frontCamera},
                      creationParamsCodec: const StandardMessageCodec(),
                    )
                  : AndroidView(
                      key: ValueKey(frontCamera),
                      viewType: 'bim/camera_view',
                      creationParams: {'front': frontCamera},
                      creationParamsCodec: const StandardMessageCodec(),
                    ),
            ),
            RepaintBoundary(
              child: BlocBuilder<FrameCubit, FrameState>(
                buildWhen: (p, c) => p.frame != c.frame,
                builder: (context, s) => CustomPaint(painter: HandOverlayPainter(s.frame, color)),
              ),
            ),
          ],
        ),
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
