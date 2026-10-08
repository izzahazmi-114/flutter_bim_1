import 'dart:math';

import 'package:flutter/material.dart';

part 'avatar_frames.dart';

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

  /// Stands in for an emoji: the Merdeka frame's crescent and star are drawn.
  static const _merdekaBadge = 'crescent-star';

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
    'mint': (LinearGradient(colors: [Color(0xFF6EE7B7), Color(0xFF059669)]), null),
    'bubblegum': (LinearGradient(colors: [Color(0xFFF9A8D4), Color(0xFFA855F7)]), null),
    'ice': (LinearGradient(colors: [Color(0xFFE0F2FE), Color(0xFF7DD3FC), Color(0xFF0284C7)]), '❄️'),
    'fire': (
      SweepGradient(
        colors: [Color(0xFFDC2626), Color(0xFFF97316), Color(0xFFFACC15), Color(0xFFF97316), Color(0xFFDC2626)],
      ),
      '🔥',
    ),
    // Jalur Gemilang: red and white stripes.
    'merdeka': (
      SweepGradient(
        colors: [
          Color(0xFFDC2626), Color(0xFFDC2626), Colors.white, Colors.white, //
          Color(0xFFDC2626), Color(0xFFDC2626), Colors.white, Colors.white, //
          Color(0xFFDC2626), Color(0xFFDC2626), Colors.white, Colors.white, //
          Color(0xFF1D4ED8), Color(0xFF1D4ED8),
        ],
        stops: [0, .08, .08, .16, .16, .24, .24, .32, .32, .40, .40, .48, .48, 1],
      ),
      _merdekaBadge,
    ),
    'neon': (LinearGradient(colors: [Color(0xFF22D3EE), Color(0xFFE879F9)]), null),
    'sakura': (LinearGradient(colors: [Color(0xFFFBCFE8), Color(0xFFF472B6)]), '🌸'),
    'heart': (LinearGradient(colors: [Color(0xFFFB7185), Color(0xFFE11D48)]), '❤️'),
    'batik': (
      SweepGradient(
        colors: [
          Color(0xFF92400E),
          Color(0xFFD97706),
          Color(0xFFFDE68A),
          Color(0xFF78350F),
          Color(0xFFB45309),
          Color(0xFFFEF3C7),
          Color(0xFF92400E),
        ],
      ),
      null,
    ),
    'galaxy': (
      SweepGradient(
        colors: [
          Color(0xFF1E1B4B),
          Color(0xFF7C3AED),
          Color(0xFFEC4899),
          Color(0xFF1E1B4B),
          Color(0xFF2563EB),
          Color(0xFF1E1B4B),
        ],
      ),
      '✨',
    ),
    'royal': (LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFF4C1D95)]), '👑'),
    // Drawn as a race track by _RaceTrack; the gradient is the fallback.
    'f1': (LinearGradient(colors: [Color(0xFF374151), Color(0xFF374151)]), '🏎️'),
    'diamond': (
      SweepGradient(
        colors: [Color(0xFF67E8F9), Color(0xFFE0E7FF), Color(0xFFA78BFA), Color(0xFFF0ABFC), Color(0xFF67E8F9)],
      ),
      '💎',
    ),
    'candy': (LinearGradient(colors: [Color(0xFFF9A8D4), Color(0xFFEC4899)]), null),
    'jungle': (LinearGradient(colors: [Color(0xFF14532D), Color(0xFF16A34A)]), null),
    'koi': (SweepGradient(colors: [Color(0xFF0E7490), Color(0xFF67E8F9), Color(0xFF0E7490)]), null),
    'arcade': (LinearGradient(colors: [Color(0xFF312E81), Color(0xFF0F172A)]), null),
    'orbit': (SweepGradient(colors: [Color(0xFF1E1B4B), Color(0xFF7C3AED), Color(0xFF1E1B4B)]), null),
    'dragonscale': (LinearGradient(colors: [Color(0xFF064E3B), Color(0xFF059669)]), null),
  };

  @override
  Widget build(BuildContext context) {
    final style = empty ? null : _frames[frame];
    if (style == null) return _circle(context, size);
    final (gradient, badge) = style;
    // Illustrated frames need room for their motifs at profile and shop sizes.
    final illustrated = _CollectibleFrame.ids.contains(frame);
    final ring = max(2.0, size * (frame == 'f1' || illustrated ? 0.12 : 0.08));
    // Pale stripes need an edge to show against a light background.
    final edge = switch (frame) {
      'merdeka' => const Color(0xFF1D4ED8),
      'royal' => const Color(0xFFFACC15),
      _ => null,
    };
    // Neon glows.
    final glow = frame == 'neon' ? const Color(0xFFE879F9) : null;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            // F1: a race track painted over the plain ring.
            foregroundPainter: frame == 'f1'
                ? _RaceTrack(width: ring)
                : illustrated
                ? _CollectibleFrame(frame!)
                : null,
            child: Container(
              padding: EdgeInsets.all(ring),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: gradient,
                border: edge == null ? null : Border.all(color: edge, width: max(1.0, size * 0.025)),
                boxShadow: glow == null
                    ? null
                    : [
                        BoxShadow(color: glow, blurRadius: size * 0.14, spreadRadius: size * 0.02),
                        BoxShadow(color: const Color(0xFF22D3EE).withValues(alpha: 0.8), blurRadius: size * 0.26),
                      ],
              ),
              child: Container(
                padding: EdgeInsets.all(ring * 0.4),
                decoration: BoxDecoration(shape: BoxShape.circle, color: Theme.of(context).colorScheme.surface),
                child: _circle(context, size - ring * 2.8),
              ),
            ),
          ),
          if (badge == _merdekaBadge)
            Positioned(
              right: -size * 0.08,
              top: -size * 0.08,
              child: CustomPaint(size: Size.square(size * 0.4), painter: const _CrescentAndStar()),
            )
          else if (badge != null)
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

/// The Jalur Gemilang's canton: a yellow crescent and 14-point star on blue.
class _CrescentAndStar extends CustomPainter {
  const _CrescentAndStar();

  static const _blue = Color(0xFF1D4ED8);
  static const _yellow = Color(0xFFFACC15);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    canvas.drawCircle(c, r, Paint()..color = _blue);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.0, r * 0.12),
    );
    // Crescent: a yellow circle with a blue one cut out of it.
    final moon = Offset(c.dx - r * 0.22, c.dy);
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moon, radius: r * 0.52)),
      Path()..addOval(Rect.fromCircle(center: moon.translate(r * 0.2, 0), radius: r * 0.44)),
    );
    canvas.drawPath(crescent, Paint()..color = _yellow);
    // The 14-point star.
    final star = Path();
    final sc = Offset(c.dx + r * 0.36, c.dy);
    for (var i = 0; i < 28; i++) {
      final len = i.isEven ? r * 0.36 : r * 0.16;
      final a = -pi / 2 + i * pi / 14;
      final p = sc + Offset(cos(a) * len, sin(a) * len);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(star..close(), Paint()..color = _yellow);
  }

  @override
  bool shouldRepaint(_CrescentAndStar oldDelegate) => false;
}

/// The F1 frame: a ring of race track (asphalt, a dashed white centre line)
/// with red and white kerbs round the outside.
class _RaceTrack extends CustomPainter {
  const _RaceTrack({required this.width});

  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final kerb = width * 0.3;
    // Asphalt.
    canvas.drawCircle(
      c,
      outer - width / 2,
      Paint()
        ..color = const Color(0xFF374151)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
    // Kerbs: red and white blocks round the outside.
    const blocks = 32;
    final kerbPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = kerb;
    final kerbRect = Rect.fromCircle(center: c, radius: outer - kerb / 2);
    for (var i = 0; i < blocks; i++) {
      kerbPaint.color = i.isEven ? const Color(0xFFDC2626) : Colors.white;
      canvas.drawArc(kerbRect, i * 2 * pi / blocks, 2 * pi / blocks, false, kerbPaint);
    }
    // Dashed white centre line on the asphalt.
    const dashes = 20;
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, width * 0.1);
    final lineRect = Rect.fromCircle(center: c, radius: outer - kerb - (width - kerb) / 2);
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(lineRect, i * 2 * pi / dashes, pi / dashes, false, line);
    }
  }

  @override
  bool shouldRepaint(_RaceTrack old) => old.width != width;
}
