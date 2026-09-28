import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/recognition_controller.dart';
import 'hand_camera_view.dart';

/// Camera preview for a [RecognitionController], including the permission
/// prompt. Rebuilds itself on every frame.
class RecognitionCamera extends StatelessWidget {
  const RecognitionCamera({super.key, required this.controller});

  final RecognitionController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final permission = controller.permission;
        if (permission == null) return const Center(child: CircularProgressIndicator());
        if (!permission.isGranted) return _PermissionMessage(onRetry: controller.start);
        return Stack(
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: HandCameraView(frontCamera: controller.frontCamera, frame: controller.frame),
              ),
            ),
            // Diagnostics: shows whether frames arrive from the native side.
            Positioned(
              left: 8,
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                color: controller.error != null ? Colors.red.withValues(alpha: 0.85) : Colors.black54,
                child: Text(
                  controller.error ??
                      'frames: ${controller.framesReceived} · hands: ${controller.frame?.hands.length ?? 0}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PermissionMessage extends StatelessWidget {
  const _PermissionMessage({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography_outlined, size: 48),
            const SizedBox(height: 12),
            const Text('Camera permission is needed to recognise signs.', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Allow camera')),
            TextButton(onPressed: openAppSettings, child: const Text('Open settings')),
          ],
        ),
      ),
    );
  }
}
