import 'dart:math';

import 'package:flutter/material.dart';

/// A player's profile picture, or their first letter on a colour picked
/// from their name when they have none (or it can't load). With a [frame]
/// from the shop, a coloured ring (and maybe a badge) goes around it,
/// within the same [size].
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.url, this.size = 40, this.empty = false, this.frame});

  final String name;
  final String? url;
  final double size;

  /// An unfilled spot (e.g. on the podium): "?" on a faint circle.
  final bool empty;

  /// Shop frame id (see ShopItem), or null.
  final String? frame;

  /// Ring colours and an optional corner badge per frame.
  static const _frames = <String, (Gradient, String?)>{
    'gold': (LinearGradient(colors: [Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFFB45309)]), null),
    'ocean': (LinearGradient(colors: [Color(0xFF22D3EE), Color(0xFF2563EB)]), null),
    'sunset': (LinearGradient(colors: [Color(0xFFF97316), Color(0xFFDB2777)]), null),
    'hibiscus': (LinearGradient(colors: [Color(0xFFF87171), Color(0xFFB91C1C)]), '🌺'),
    'rainbow': (
      SweepGradient(
        colors: [
          Color(0xFFEF4444),
          Color(0xFFF97316),
          Color(0xFFFACC15),
          Color(0xFF22C55E),
          Color(0xFF3B82F6),
          Color(0xFF8B5CF6),
          Color(0xFFEF4444),
        ],
      ),
      null,
    ),
    'starry': (LinearGradient(colors: [Color(0xFF1E1B4B), Color(0xFF7C3AED)]), '⭐'),
  };

  @override
  Widget build(BuildContext context) {
    final style = empty ? null : _frames[frame];
    if (style == null) return _circle(context, size);
    final (gradient, badge) = style;
    final ring = max(2.0, size * 0.08);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: EdgeInsets.all(ring),
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: gradient),
            child: Container(
              padding: EdgeInsets.all(ring * 0.4),
              decoration: BoxDecoration(shape: BoxShape.circle, color: Theme.of(context).colorScheme.surface),
              child: _circle(context, size - ring * 2.8),
            ),
          ),
          if (badge != null)
            Positioned(
              right: -size * 0.06,
              top: -size * 0.06,
              child: Text(badge, style: TextStyle(fontSize: size * 0.3)),
            ),
        ],
      ),
    );
  }

  Widget _circle(BuildContext context, double size) {
    final letter = Center(
      child: Text(
        empty ? '?' : _initial(name),
        style: TextStyle(color: Colors.white, fontSize: size * 0.4, fontWeight: FontWeight.w800),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: empty ? Colors.white24 : colorFor(name)),
      clipBehavior: Clip.antiAlias,
      child: url == null || empty
          ? letter
          : Image.network(
              url!,
              fit: BoxFit.cover,
              width: size,
              height: size,
              // Fetch a small copy, not the full picture.
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
              errorBuilder: (_, _, _) => letter,
              loadingBuilder: (_, child, progress) => progress == null ? child : letter,
            ),
    );
  }

  static String _initial(String name) => name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();

  /// Same colour for the same name every time.
  static Color colorFor(String name) {
    const colors = [
      Color(0xFF2563EB),
      Color(0xFF0D9488),
      Color(0xFFDB2777),
      Color(0xFFEA580C),
      Color(0xFF7C3AED),
      Color(0xFF16A34A),
    ];
    return colors[name.codeUnits.fold(0, (a, c) => a + c) % colors.length];
  }
}
