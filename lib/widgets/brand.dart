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

/// Section header (shadcn style): bordered card with a small tinted icon,
/// title, muted subtitle and optional extra content.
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

  /// Kept for callers; the minimal header tints the icon from [color] instead.
  final Color soft;

  /// Kept for callers; unused by the minimal header.
  final Color onColor;

  /// Optional extra content under the subtitle, e.g. a progress bar.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: theme.colorScheme.outline),
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleLarge),
                    Text(subtitle, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          if (child != null) ...[const SizedBox(height: 14), child!],
        ],
      ),
    );
  }
}
