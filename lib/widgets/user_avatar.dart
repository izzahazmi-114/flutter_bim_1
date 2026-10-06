import 'package:flutter/material.dart';

/// A player's profile picture, or their first letter on a colour picked
/// from their name when they have none (or it can't load).
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.url, this.size = 40, this.empty = false});

  final String name;
  final String? url;
  final double size;

  /// An unfilled spot (e.g. on the podium): "?" on a faint circle.
  final bool empty;

  @override
  Widget build(BuildContext context) {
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
