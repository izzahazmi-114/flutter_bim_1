import 'dart:math';

import 'package:flutter/material.dart';

/// Colourful paper pieces that fall once over [child]'s area, then stop.
/// Draws nothing when the phone asks for reduced motion.
class Confetti extends StatefulWidget {
  const Confetti({super.key, this.pieces = 70, this.duration = const Duration(milliseconds: 2800)});

  final int pieces;
  final Duration duration;

  static const colors = [
    Color(0xFFF43F5E),
    Color(0xFFF59E0B),
    Color(0xFFFACC15),
    Color(0xFF22C55E),
    Color(0xFF0EA5E9),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
  ];

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _Piece {
  _Piece(Random r)
    : x = r.nextDouble(),
      startY = -0.05 - r.nextDouble() * 0.35,
      fall = 0.9 + r.nextDouble() * 0.6,
      sway = 0.02 + r.nextDouble() * 0.05,
      swaySpeed = 2 + r.nextDouble() * 4,
      phase = r.nextDouble() * pi * 2,
      spin = (r.nextDouble() - 0.5) * 16,
      size = 6 + r.nextDouble() * 6,
      round = r.nextInt(4) == 0,
      color = Confetti.colors[r.nextInt(Confetti.colors.length)];

  final double x, startY, fall, sway, swaySpeed, phase, spin, size;
  final bool round;
  final Color color;
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: widget.duration);
  late final _pieces = List.generate(widget.pieces, (_) => _Piece(Random()));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_controller.isAnimating && !_controller.isCompleted) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_pieces, _controller)),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.progress) : super(repaint: progress);

  final List<_Piece> pieces;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t == 0 || t == 1) return;
    final fade = t < 0.8 ? 1.0 : (1 - t) / 0.2;
    final paint = Paint();
    for (final p in pieces) {
      final y = (p.startY + t * p.fall * 1.3) * size.height;
      if (y < -20 || y > size.height + 20) continue;
      final x = (p.x + sin(t * p.swaySpeed * pi + p.phase) * p.sway) * size.width;
      paint.color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.phase + t * p.spin);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2.4, paint);
      } else {
        // Squash the width over time so pieces look like they flutter.
        final w = p.size * (0.35 + 0.65 * cos(t * p.spin + p.phase).abs());
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: w, height: p.size * 0.6), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
