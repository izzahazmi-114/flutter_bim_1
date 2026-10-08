part of 'mascot.dart';

/// Extra wardrobe pieces use the same body, thumb and shoe transforms as
/// Bimo's original clothes, so they follow his dance poses.
extension _CollectibleOutfits on _MascotPainter {
  void _frogHat(Canvas canvas) {
    const green = Color(0xFF84CC16), edge = Color(0xFF3F6212);
    final crown = Path()
      ..moveTo(115, 112)
      ..lineTo(130, 57)
      ..quadraticBezierTo(194, 28, 258, 59)
      ..lineTo(276, 114)
      ..close();
    canvas.drawPath(crown, _fill(green));
    canvas.drawPath(crown, _stroke(edge, 5));
    final brim = Path()
      ..moveTo(115, 98)
      ..quadraticBezierTo(195, 121, 276, 99)
      ..lineTo(296, 122)
      ..quadraticBezierTo(195, 153, 94, 122)
      ..close();
    canvas.drawPath(brim, _fill(const Color(0xFFA3E635)));
    canvas.drawPath(brim, _stroke(edge, 5));
    for (final x in [153.0, 237.0]) {
      canvas.drawCircle(Offset(x, 55), 22, _fill(green));
      canvas.drawCircle(Offset(x, 55), 22, _stroke(edge, 4));
      canvas.drawCircle(Offset(x, 54), 12, _fill(Colors.white));
      canvas.drawCircle(Offset(x + 2, 54), 6, _fill(edge));
      canvas.drawCircle(Offset(x + 4, 51), 2, _fill(Colors.white));
    }
    canvas.drawArc(const Rect.fromLTRB(178, 71, 212, 91), 0, pi, false, _stroke(edge, 3));
    for (final x in [163.0, 226.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 83), width: 15, height: 7), _fill(const Color(0xFFFDA4AF)));
    }
  }

  void _dragonHorns(Canvas canvas) {
    canvas.drawArc(const Rect.fromLTRB(108, 66, 290, 150), pi, pi, false, _stroke(const Color(0xFF166534), 14));
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(200, 0);
      canvas.scale(side, 1);
      final horn = Path()
        ..moveTo(53, 100)
        ..quadraticBezierTo(100, 84, 78, 24)
        ..quadraticBezierTo(73, 63, 39, 81)
        ..close();
      canvas.drawPath(horn, _fill(const Color(0xFFFDE68A)));
      canvas.drawPath(horn, _stroke(const Color(0xFFB45309), 4));
      canvas.drawLine(const Offset(52, 79), const Offset(70, 88), _stroke(const Color(0xFFF59E0B), 3));
      canvas.drawLine(const Offset(65, 63), const Offset(80, 69), _stroke(const Color(0xFFF59E0B), 3));
      canvas.restore();
    }
    for (final (x, y) in [(177.0, 80.0), (200.0, 73.0), (223.0, 80.0)]) {
      canvas.drawPath(
        Path()
          ..moveTo(x - 10, y + 14)
          ..lineTo(x, y - 9)
          ..lineTo(x + 10, y + 14)
          ..close(),
        _fill(const Color(0xFF22C55E)),
      );
    }
  }

  Path _outfitStar(Offset center, double radius) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final p = center + Offset(cos(a), sin(a)) * (i.isEven ? radius : radius * 0.53);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  void _starGlasses(Canvas canvas) {
    const pink = Color(0xFFDB2777);
    canvas.drawLine(const Offset(128, 271), const Offset(113, 261), _stroke(pink, 6));
    canvas.drawLine(const Offset(270, 271), const Offset(291, 261), _stroke(pink, 6));
    canvas.drawLine(const Offset(190, 276), const Offset(213, 276), _stroke(pink, 6));
    for (final x in [168.0, 234.0]) {
      final star = _outfitStar(Offset(x, 277), 32);
      canvas.drawPath(star, _fill(const Color(0x334C1D95)));
      canvas.drawPath(star, _stroke(pink, 6));
      canvas.drawLine(Offset(x - 9, 267), Offset(x - 3, 259), _stroke(const Color(0xFFFBCFE8), 3));
    }
  }

  void _satchel(Canvas canvas) {
    canvas.drawPath(
      Path()
        ..moveTo(126, 218)
        ..quadraticBezierTo(117, 328, 263, 346),
      _stroke(const Color(0xFF78350F), 13),
    );
    canvas.drawPath(
      Path()
        ..moveTo(126, 218)
        ..quadraticBezierTo(117, 328, 263, 346),
      _stroke(const Color(0xFFD97706), 7),
    );
    final bag = RRect.fromLTRBR(232, 321, 302, 382, const Radius.circular(12));
    canvas.drawRRect(bag, _fill(const Color(0xFFD97706)));
    canvas.drawRRect(bag, _stroke(const Color(0xFF78350F), 4));
    canvas.drawRRect(RRect.fromLTRBR(232, 321, 302, 345, const Radius.circular(10)), _fill(const Color(0xFFFBBF24)));
    canvas.drawCircle(const Offset(267, 344), 4, _fill(const Color(0xFF78350F)));
    canvas.drawCircle(const Offset(268, 364), 12, _fill(const Color(0xFFECFDF5)));
    canvas.drawPath(
      Path()
        ..moveTo(258, 370)
        ..lineTo(267, 358)
        ..lineTo(278, 370)
        ..close(),
      _fill(const Color(0xFF0F766E)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(263, 363)
        ..lineTo(267, 358)
        ..lineTo(272, 364)
        ..close(),
      _fill(Colors.white),
    );
  }

  void _cometCuff(Canvas canvas) {
    final band = RRect.fromLTRBR(94, 258, 150, 283, const Radius.circular(8));
    canvas.drawRRect(band, _fill(const Color(0xFFE2E8F0)));
    canvas.drawRRect(band, _stroke(const Color(0xFF64748B), 3));
    for (var i = 0; i < 3; i++) {
      canvas.drawLine(
        Offset(103, 265 + i * 6.0),
        Offset(122 - i * 3.0, 263 + i * 6.0),
        _stroke(const Color(0xFF8B5CF6), 3),
      );
    }
    final star = _outfitStar(const Offset(130, 270), 14);
    canvas.drawPath(star, _fill(const Color(0xFFFDE047)));
    canvas.drawPath(star, _stroke(const Color(0xFFCA8A04), 2));
  }

  void _moonBoot(Canvas canvas, double x, double toe) {
    final boot = RRect.fromLTRBR(x - 22, 403, x + 22, 442, const Radius.circular(10));
    canvas.drawRRect(boot, _fill(const Color(0xFFE2E8F0)));
    canvas.drawRRect(boot, _stroke(const Color(0xFF64748B), 3));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x + toe * 9, 436), width: 54, height: 22),
      _fill(const Color(0xFFCBD5E1)),
    );
    canvas.drawRRect(
      RRect.fromLTRBR(x - 27, 439, x + 28, 450, const Radius.circular(5)),
      _fill(const Color(0xFF7C3AED)),
    );
    canvas.drawLine(Offset(x - 20, 443), Offset(x + 21, 443), _stroke(const Color(0xFF67E8F9), 4));
    canvas.drawLine(Offset(x - 13, 414), Offset(x + 13, 414), _stroke(Colors.white, 4));
    canvas.drawLine(Offset(x - 13, 423), Offset(x + 13, 423), _stroke(const Color(0xFF94A3B8), 3));
    canvas.drawCircle(Offset(x + toe * 14, 410), 4, _fill(const Color(0xFF22D3EE)));
  }

  void _dragonBack(Canvas canvas) {
    final sway = sin(bob.value * 2 * pi) * 10 + _pose.lean * 30;
    final tail = Path()
      ..moveTo(258, 342)
      ..cubicTo(302, 380, 349, 389, 360, 328 + sway)
      ..quadraticBezierTo(382, 410, 308, 403)
      ..quadraticBezierTo(278, 398, 255, 368)
      ..close();
    canvas.drawPath(tail, _fill(const Color(0xFF22C55E)));
    canvas.drawPath(tail, _stroke(const Color(0xFF166534), 5));
    canvas.drawPath(
      Path()
        ..moveTo(351, 345 + sway)
        ..lineTo(360, 318 + sway)
        ..lineTo(372, 340 + sway)
        ..close(),
      _fill(const Color(0xFFFBBF24)),
    );
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(200 + side * 73, 291);
      canvas.scale(side, 1);
      canvas.rotate(sin(bob.value * 2 * pi) * 0.07 + _pose.lean * side);
      final wing = Path()
        ..moveTo(0, 34)
        ..lineTo(16, -72)
        ..quadraticBezierTo(63, -49, 100, -75)
        ..lineTo(77, -6)
        ..quadraticBezierTo(43, -25, 34, 20)
        ..quadraticBezierTo(18, 4, 0, 34)
        ..close();
      canvas.drawPath(wing, _fill(const Color(0xFFC4B5FD)));
      canvas.drawPath(wing, _stroke(const Color(0xFF166534), 5));
      canvas.drawLine(const Offset(0, 34), const Offset(100, -75), _stroke(const Color(0xFF16A34A), 4));
      canvas.drawLine(const Offset(0, 34), const Offset(16, -72), _stroke(const Color(0xFF16A34A), 5));
      canvas.restore();
    }
  }

  void _dragonBelly(Canvas canvas) {
    final belly = RRect.fromLTRBR(148, 333, 254, 374, const Radius.circular(20));
    canvas.drawRRect(belly, _fill(const Color(0xFFFEF3C7)));
    canvas.drawRRect(belly, _stroke(const Color(0xFFD97706), 3));
    for (final y in [345.0, 358.0]) {
      canvas.drawLine(Offset(160, y), Offset(242, y), _stroke(const Color(0xFFFBBF24), 3));
    }
  }

  void _fireflies(Canvas canvas) {
    for (final (i, anchor) in const [
      Offset(45, 160),
      Offset(336, 90),
      Offset(349, 330),
      Offset(61, 375),
      Offset(298, 42),
    ].indexed) {
      final phase = bob.value * 2 * pi + i * 1.7;
      final p = anchor + Offset(sin(phase) * 10, cos(phase) * 14);
      final pulse = 0.6 + 0.4 * sin(phase).abs();
      canvas.drawCircle(
        p,
        22,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFDE047).withValues(alpha: pulse * 0.55),
              const Color(0x00FDE047),
            ],
          ).createShader(Rect.fromCircle(center: p, radius: 22)),
      );
      for (final side in [-1.0, 1.0]) {
        canvas.drawOval(
          Rect.fromCenter(center: p + Offset(side * 6, -5), width: 10, height: 6),
          _fill(const Color(0xCCBAE6FD)),
        );
      }
      canvas.drawCircle(p, 5, _fill(const Color(0xFFFEF08A)));
      canvas.drawCircle(p.translate(0, -4), 2.5, _fill(const Color(0xFF365314)));
    }
  }
}
