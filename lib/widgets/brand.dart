import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

const bimTagline = 'Same Hands, More Voices.';

/// App mark: a rounded hand with a small speech bubble. Flat, no images.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 56, this.color = BimColors.blue, this.bubble = BimColors.yellow});

  final double size;
  final Color color;
  final Color bubble;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * 0.32)),
            alignment: Alignment.center,
            child: Icon(Icons.back_hand_rounded, color: Colors.white, size: size * 0.55),
          ),
          Positioned(
            right: -size * 0.02,
            top: -size * 0.02,
            child: Icon(Icons.chat_bubble_rounded, color: bubble, size: size * 0.36),
          ),
        ],
      ),
    );
  }
}

/// Section header: soft tinted card with an icon badge, title, subtitle and
/// a few decorative dots/curves. Static — painted once, never animated.
class FeatureHeader extends StatelessWidget {
  const FeatureHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.soft,
    this.onColor = Colors.white,
    this.child,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color soft;

  /// Icon colour on [color] (navy on yellow, white otherwise).
  final Color onColor;

  /// Optional extra content under the subtitle, e.g. a progress bar.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(AppTheme.radius + 4)),
        clipBehavior: Clip.antiAlias,
        child: CustomPaint(
          painter: _Decor(color),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
                  child: Icon(icon, color: onColor, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 2),
                      Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      if (child != null) ...[const SizedBox(height: 12), child!],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Decor extends CustomPainter {
  _Decor(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color.withValues(alpha: 0.16);
    // Large soft circle bleeding off the top-right corner.
    canvas.drawCircle(Offset(size.width + 10, -20), 90, fill);
    // A curved line, like a hand-drawn gesture trail.
    final stroke = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(size.width - 120, size.height - 14)
      ..quadraticBezierTo(size.width - 70, size.height - 44, size.width - 24, size.height - 22);
    canvas.drawPath(path, stroke);
    // Dots.
    final dot = Paint()..color = color.withValues(alpha: 0.35);
    canvas.drawCircle(Offset(size.width - 44, 22), 4, dot);
    canvas.drawCircle(Offset(size.width - 26, 40), 3, dot);
    canvas.drawCircle(Offset(size.width - 60, 46), 2.5, dot);
  }

  @override
  bool shouldRepaint(_Decor old) => old.color != color;
}
