import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../cubits/frame_cubit.dart';
import '../cubits/recognition_cubit.dart';
import 'hand_camera_view.dart';

/// Camera preview for the [RecognitionCubit] in context, including the
/// permission prompt. Rebuilds only when permission or camera side change.
class RecognitionCamera extends StatelessWidget {
  const RecognitionCamera({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecognitionCubit, RecognitionState>(
      buildWhen: (p, c) => p.permission != c.permission || p.frontCamera != c.frontCamera,
      builder: (context, state) {
        final permission = state.permission;
        if (permission == null) return const Center(child: CircularProgressIndicator());
        if (!permission.isGranted) return _PermissionMessage(onRetry: context.read<RecognitionCubit>().start);
        return Stack(
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radius),
                child: HandCameraView(frontCamera: state.frontCamera),
              ),
            ),
            const Positioned(left: 8, top: 8, right: 8, child: _Diagnostics()),
          ],
        );
      },
    );
  }
}

/// Shows whether frames arrive from the native side.
class _Diagnostics extends StatelessWidget {
  const _Diagnostics();

  @override
  Widget build(BuildContext context) {
    final error = context.select((RecognitionCubit c) => c.state.error);
    final f = context.watch<FrameCubit>().state;
    final text = error ?? 'frames: ${f.framesReceived} · hands: ${f.frame?.hands.length ?? 0}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: error != null ? Colors.red.withValues(alpha: 0.85) : Colors.black54,
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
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
