import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../cubits/frame_cubit.dart';
import '../cubits/recognition_cubit.dart';
import '../theme/learn_style.dart';
import 'hand_camera_view.dart';

/// Camera preview for the [RecognitionCubit] in context, including the
/// permission prompt, on a dark rounded stage with a framing guide.
/// Rebuilds only when permission, camera side or mode change.
class RecognitionCamera extends StatelessWidget {
  const RecognitionCamera({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(color: const Color(0xFF0B0B0F), child: _stage()),
    );
  }

  Widget _stage() {
    if (kIsWeb) return const _DownloadAppMessage();
    return BlocBuilder<RecognitionCubit, RecognitionState>(
      buildWhen: (p, c) => p.permission != c.permission || p.frontCamera != c.frontCamera || p.mode != c.mode,
      builder: (context, state) {
        final permission = state.permission;
        if (permission == null) return const Center(child: CircularProgressIndicator(color: Colors.white));
        if (!permission.isGranted) return _PermissionMessage(onRetry: context.read<RecognitionCubit>().start);
        final color = LearnStyle.of(state.mode).color;
        return Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: HandCameraView(frontCamera: state.frontCamera, color: color),
            ),
            // Static corner brackets: painted once, never per frame.
            IgnorePointer(
              child: RepaintBoundary(child: CustomPaint(painter: _Brackets(color))),
            ),
            const Positioned(left: 12, right: 12, bottom: 12, child: Center(child: _HandStatus())),
            if (kDebugMode) const Positioned(left: 12, bottom: 56, child: _Diagnostics()),
            const Positioned(left: 12, right: 12, bottom: 56, child: _Error()),
          ],
        );
      },
    );
  }
}

/// Shown in the web version, where camera recognition isn't available:
/// points people to the Android app download page.
class _DownloadAppMessage extends StatelessWidget {
  const _DownloadAppMessage();

  static final _downloadPage = Uri.parse('https://izzah114-bim-sign.static.hf.space');

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.photo_camera_outlined, color: Colors.white, size: 40),
            const SizedBox(height: 12),
            const Text(
              'Download the app to use the camera',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Signing to the camera works in the Android app. '
              'You can still explore the dictionary, lessons and Bimo shop here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => launchUrl(_downloadPage, webOnlyWindowName: '_blank'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF0B0B0F),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              ),
              icon: const Icon(Icons.download_rounded),
              label: const Text('Download for Android'),
            ),
            const SizedBox(height: 8),
            const Text(
              'iPhone app coming soon.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Hand detected" / "Show your hand" pill. Rebuilds only when that flips.
class _HandStatus extends StatelessWidget {
  const _HandStatus();

  @override
  Widget build(BuildContext context) {
    final hasHand = context.select((FrameCubit c) => c.state.frame?.primaryHand != null);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: hasHand ? const Color(0xFF22C55E) : Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        hasHand ? '✋ Hand detected' : '👋 Show your hand in the frame',
        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _Brackets extends CustomPainter {
  _Brackets(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const inset = 18.0;
    const len = 28.0;
    final r = Rect.fromLTRB(inset, inset, size.width - inset, size.height - inset);
    for (final (c, dx, dy) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(c, c.translate(len * dx, 0), p);
      canvas.drawLine(c, c.translate(0, len * dy), p);
    }
  }

  @override
  bool shouldRepaint(_Brackets old) => old.color != color;
}

/// Debug builds only: whether frames arrive from the native side.
class _Diagnostics extends StatelessWidget {
  const _Diagnostics();

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FrameCubit>().state;
    return Text(
      'frames ${f.framesReceived} · hands ${f.frame?.hands.length ?? 0}',
      style: const TextStyle(color: Colors.white70, fontSize: 10),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error();

  @override
  Widget build(BuildContext context) {
    final error = context.select((RecognitionCubit c) => c.state.error);
    if (error == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(8)),
      child: Text(error, style: const TextStyle(color: Colors.white, fontSize: 12)),
    );
  }
}

class _PermissionMessage extends StatelessWidget {
  const _PermissionMessage({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // Scrolls when the camera area is short (e.g. a phone on its side).
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('📷', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            const Text(
              'Camera access is needed to recognise your signs.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
              onPressed: onRetry,
              child: const Text('Allow camera'),
            ),
            TextButton(
              onPressed: openAppSettings,
              child: const Text('Open settings', style: TextStyle(color: Colors.white70)),
            ),
          ],
        ),
      ),
    );
  }
}
