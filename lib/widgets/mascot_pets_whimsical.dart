part of 'mascot.dart';

/// Fantasy and funny pets share the same little stage beside Bimo.
extension _WhimsicalPetPainter on _MascotPainter {
  void _petShadow(Canvas canvas) => canvas.drawOval(
    const Rect.fromLTRB(-33, 25, 35, 33), _fill(_MascotPainter._navy.withValues(alpha: .12)),
  );

  void _petFace(Canvas canvas, {double y = -12, bool asleep = false}) {
    for (final x in [-9.0, 9.0]) {
      if (asleep) {
        canvas.drawArc(Rect.fromCenter(center: Offset(x, y), width: 9, height: 6), 0, pi, false, _stroke(_MascotPainter._navy, 2));
      } else {
        canvas.drawCircle(Offset(x, y), 2.8, _fill(_MascotPainter._navy));
      }
    }
    canvas.drawArc(Rect.fromCenter(center: Offset(0, y + 9), width: 13, height: 7), 0, pi, false, _stroke(_MascotPainter._navy, 1.8));
  }

  Path _petStar(double outer, double inner) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -pi / 2 + i * pi / 5;
      final radius = i.isEven ? outer : inner;
      final point = Offset(cos(angle) * radius, sin(angle) * radius);
      if (i == 0) { path.moveTo(point.dx, point.dy); } else { path.lineTo(point.dx, point.dy); }
    }
    return path..close();
  }

  void _miniDragon(Canvas canvas, double phase) {
    _petShadow(canvas);
    canvas.save();
    canvas.translate(0, sin(phase) * 3);
    final wing = sin(phase * 3) * 6;
    canvas.drawPath(Path()..moveTo(-14, -8)..quadraticBezierTo(-45, -37 - wing, -34, 2)..lineTo(-15, 13)..close(), _fill(const Color(0xFF86EFAC)));
    canvas.drawPath(Path()..moveTo(17, 12)..quadraticBezierTo(48, 23, 42, 4)..lineTo(24, 7)..close(), _fill(const Color(0xFF0D9488)));
    canvas.drawOval(const Rect.fromLTRB(-25, -4, 26, 29), _fill(const Color(0xFF14B8A6)));
    canvas.drawOval(const Rect.fromLTRB(-25, -4, 26, 29), _stroke(const Color(0xFF0F766E), 2));
    canvas.drawCircle(const Offset(3, -21), 23, _fill(const Color(0xFF14B8A6)));
    canvas.drawCircle(const Offset(3, -21), 23, _stroke(const Color(0xFF0F766E), 2));
    for (final x in [-11.0, 4.0, 18.0]) canvas.drawPath(Path()..moveTo(x, -37)..lineTo(x + 6, -49)..lineTo(x + 10, -34)..close(), _fill(const Color(0xFFA7F3D0)));
    canvas.drawCircle(const Offset(-3, -24), 3, _fill(_MascotPainter._navy));
    canvas.drawCircle(const Offset(21, -17), 2, _fill(const Color(0xFF0F766E)));
    canvas.drawArc(const Rect.fromLTRB(9, -14, 24, -5), 0, pi, false, _stroke(_MascotPainter._navy, 2));
    canvas.restore();
    for (var i = 0; i < 3; i++) {
      final color = [const Color(0xFFF97316), const Color(0xFFFB7185), const Color(0xFFFACC15)][i];
      canvas.drawCircle(Offset(37 + i * 8, -10 - i * 6 + sin(phase * 2 + i) * 3), 4 - i * .7, _fill(color));
    }
  }

  void _booGhost(Canvas canvas, double phase) {
    canvas.save();
    canvas.translate(0, -9 + sin(phase) * 7);
    final peeking = sin(phase) > .45;
    final ghost = Path()..moveTo(-25, 24)..lineTo(-25, -18)..quadraticBezierTo(-23, -43, 0, -43)
      ..quadraticBezierTo(26, -43, 27, -17)..lineTo(27, 24)..lineTo(17, 16)..lineTo(8, 24)
      ..lineTo(0, 16)..lineTo(-9, 24)..lineTo(-17, 16)..close();
    canvas.drawPath(ghost, _fill(const Color(0xFFF8FAFC).withValues(alpha: .85)));
    canvas.drawPath(ghost, _stroke(const Color(0xFFCBD5E1), 2));
    if (peeking) canvas.drawOval(const Rect.fromLTRB(-27, -28, 6, 5), _fill(const Color(0xFFE0E7FF)));
    _petFace(canvas, y: -17, asleep: peeking);
    canvas.restore();
  }

  void _tinyUnicorn(Canvas canvas, double phase) {
    _petShadow(canvas);
    canvas.save();
    canvas.translate(0, -4 + sin(phase) * 3);
    canvas.drawPath(Path()..moveTo(17, 5)..quadraticBezierTo(42, -10, 37, 19)..lineTo(20, 26)..close(), _fill(const Color(0xFFF9A8D4)));
    canvas.drawOval(const Rect.fromLTRB(-24, 0, 25, 28), _fill(const Color(0xFFF8FAFC)));
    for (final x in [-14.0, 15.0]) canvas.drawRRect(RRect.fromLTRBR(x - 5, 16, x + 5, 33, const Radius.circular(4)), _fill(const Color(0xFFE2E8F0)));
    canvas.drawCircle(const Offset(-8, -20), 21, _fill(const Color(0xFFF8FAFC)));
    canvas.drawPath(Path()..moveTo(-25, -31)..lineTo(-19, -47)..lineTo(-10, -32)..close(), _fill(const Color(0xFFFBCFE8)));
    canvas.drawPath(Path()..moveTo(-6, -39)..lineTo(2, -61)..lineTo(8, -38)..close(), _fill(const Color(0xFFFACC15)));
    canvas.drawPath(Path()..moveTo(-24, -34)..quadraticBezierTo(-11, -48, 4, -33)..lineTo(-9, -29)..close(), _fill(const Color(0xFFC084FC)));
    canvas.drawCircle(const Offset(-15, -21), 2.8, _fill(_MascotPainter._navy));
    canvas.drawCircle(const Offset(-27, -11), 3, _fill(const Color(0xFFF9A8D4)));
    canvas.restore();
    for (var i = 0; i < 3; i++) {
      final colors = [const Color(0xFFF472B6), const Color(0xFFFACC15), const Color(0xFF60A5FA)];
      canvas.drawCircle(Offset(37 + i * 4, 17 - i * 10 + sin(phase + i) * 3), 3, _fill(colors[i]));
    }
  }

  void _cloudy(Canvas canvas, double phase) {
    canvas.save();
    canvas.translate(0, -16 + sin(phase) * 5);
    canvas.drawOval(const Rect.fromLTRB(-31, -17, 31, 19), _fill(const Color(0xFFE0F2FE)));
    for (final (x, y, r) in [(-18.0, -18.0, 17.0), (1.0, -25.0, 22.0), (21.0, -17.0, 16.0)]) {
      canvas.drawCircle(Offset(x, y), r, _fill(const Color(0xFFF8FAFC)));
    }
    if (sin(phase) > .3) {
      canvas.drawCircle(const Offset(-10, -10), 3, _fill(_MascotPainter._navy));
      canvas.drawLine(const Offset(6, -10), const Offset(14, -10), _stroke(_MascotPainter._navy, 2));
      canvas.drawArc(const Rect.fromLTRB(-6, -4, 8, 5), 0, pi, false, _stroke(_MascotPainter._navy, 2));
    } else {
      _petFace(canvas, y: -10);
    }
    canvas.restore();
  }

  void _flamey(Canvas canvas, double phase) {
    _petShadow(canvas);
    canvas.save();
    canvas.translate(sin(phase) * 4, sin(phase * 2) * 2);
    canvas.rotate(sin(phase) * .16);
    final flame = Path()..moveTo(0, -51)..quadraticBezierTo(16, -30, 10, -20)
      ..quadraticBezierTo(29, -33, 27, -6)..quadraticBezierTo(33, 19, 12, 28)
      ..quadraticBezierTo(-18, 35, -27, 10)..quadraticBezierTo(-30, -8, -13, -25)
      ..quadraticBezierTo(-13, -7, 0, -51)..close();
    canvas.drawPath(flame, _fill(const Color(0xFFF97316)));
    canvas.drawPath(Path()..moveTo(1, -26)..quadraticBezierTo(21, 0, 14, 22)..quadraticBezierTo(-13, 32, -17, 9)..quadraticBezierTo(-17, -1, 1, -26)..close(), _fill(const Color(0xFFFDE047)));
    _petFace(canvas, y: 2);
    canvas.restore();
  }

  void _starry(Canvas canvas, double phase) {
    canvas.save();
    canvas.translate(0, -13 + sin(phase) * 5);
    canvas.rotate(celebrate.value > 0 && celebrate.value < 1 ? celebrate.value * 2 * pi : sin(phase) * .12);
    final star = _petStar(33, 16);
    canvas.drawPath(star, _fill(const Color(0xFFFACC15)));
    canvas.drawPath(star, _stroke(const Color(0xFFF59E0B), 2.5));
    _petFace(canvas, y: -4);
    canvas.restore();
    if (celebrate.value > 0 && celebrate.value < 1) {
      canvas.drawCircle(const Offset(37, -41), 4, _fill(const Color(0xFF93C5FD)));
      canvas.drawCircle(const Offset(-35, -31), 3, _fill(const Color(0xFFF9A8D4)));
    }
  }

  void _luna(Canvas canvas, double phase) {
    canvas.save();
    canvas.translate(0, -14 + sin(phase) * 3);
    canvas.drawCircle(const Offset(0, -9), 34, _fill(const Color(0xFFFDE68A).withValues(alpha: .22)));
    final crescent = Path.combine(PathOperation.difference,
      Path()..addOval(const Rect.fromLTRB(-27, -39, 31, 19)),
      Path()..addOval(const Rect.fromLTRB(-12, -48, 43, 8)));
    canvas.drawPath(crescent, _fill(const Color(0xFFFDE68A)));
    canvas.drawPath(crescent, _stroke(const Color(0xFFEAB308), 2));
    canvas.drawArc(const Rect.fromLTRB(-17, -20, -6, -11), 0, pi, false, _stroke(_MascotPainter._navy, 2));
    canvas.drawCircle(const Offset(-10, -5), 2, _fill(const Color(0xFFFB7185)));
    canvas.restore();
  }

  void _mushie(Canvas canvas, double phase) {
    _petShadow(canvas);
    canvas.save();
    canvas.translate(sin(phase) * 3, -sin(phase * 2).abs() * 3);
    for (final x in [-11.0, 12.0]) canvas.drawLine(Offset(x, 16), Offset(x, 31), _stroke(const Color(0xFF92400E), 4));
    canvas.drawRRect(RRect.fromLTRBR(-20, -20, 21, 25, const Radius.circular(14)), _fill(const Color(0xFFFFF7ED)));
    canvas.drawRRect(RRect.fromLTRBR(-20, -20, 21, 25, const Radius.circular(14)), _stroke(const Color(0xFFD97706), 2));
    canvas.drawPath(Path()..moveTo(-32, -16)..quadraticBezierTo(-25, -58, 0, -54)..quadraticBezierTo(28, -57, 33, -16)..close(), _fill(const Color(0xFFEF4444)));
    for (final (x, y) in [(-17.0, -32.0), (0.0, -45.0), (18.0, -31.0)]) canvas.drawCircle(Offset(x, y), 5, _fill(Colors.white));
    _petFace(canvas, y: -4);
    canvas.restore();
  }

  void _blobbo(Canvas canvas, double phase) {
    _petShadow(canvas);
    final jump = sin(phase).abs() * 10;
    canvas.save();
    canvas.translate(0, -jump);
    canvas.scale(1 + jump / 80, 1 - jump / 80);
    final blob = Path()..moveTo(-28, 19)..quadraticBezierTo(-36, -5, -24, -23)
      ..quadraticBezierTo(-15, -37, 0, -31)..quadraticBezierTo(21, -37, 29, -12)
      ..quadraticBezierTo(35, 13, 24, 25)..quadraticBezierTo(0, 34, -28, 19)..close();
    canvas.drawPath(blob, _fill(const Color(0xFF4ADE80).withValues(alpha: .82)));
    canvas.drawPath(blob, _stroke(const Color(0xFF16A34A), 2.5));
    canvas.drawOval(const Rect.fromLTRB(-17, -24, -8, -14), _fill(Colors.white.withValues(alpha: .65)));
    _petFace(canvas, y: -9);
    canvas.restore();
  }

  void _potato(Canvas canvas, double phase) {
    _petShadow(canvas);
    canvas.save();
    canvas.translate(sin(phase) * 4, 0);
    canvas.rotate(sin(phase * 2) > .88 ? .48 : sin(phase) * .08);
    for (final x in [-14.0, 13.0]) canvas.drawLine(Offset(x, 18), Offset(x + sin(phase) * 4, 32), _stroke(const Color(0xFF78350F), 3));
    canvas.drawOval(const Rect.fromLTRB(-27, -36, 28, 25), _fill(const Color(0xFFD6A36A)));
    canvas.drawOval(const Rect.fromLTRB(-27, -36, 28, 25), _stroke(const Color(0xFF92400E), 2.5));
    for (final (x, y) in [(-18.0, -24.0), (18.0, -6.0), (2.0, 16.0)]) canvas.drawCircle(Offset(x, y), 2, _fill(const Color(0xFFB77944)));
    _petFace(canvas, y: -14);
    canvas.restore();
  }

  void _toastie(Canvas canvas, double phase) {
    _petShadow(canvas);
    final pop = sin(phase) > .65 ? 13.0 : 0.0;
    canvas.save();
    canvas.translate(0, -pop);
    for (final x in [-14.0, 14.0]) canvas.drawLine(Offset(x, 21), Offset(x, 32), _stroke(const Color(0xFF92400E), 3));
    canvas.drawRRect(RRect.fromLTRBR(-29, -43, 29, 25, const Radius.circular(15)), _fill(const Color(0xFFB45309)));
    canvas.drawRRect(RRect.fromLTRBR(-23, -36, 23, 19, const Radius.circular(11)), _fill(const Color(0xFFFDE68A)));
    _petFace(canvas, y: -14);
    canvas.restore();
  }

  void _boba(Canvas canvas, double phase) {
    _petShadow(canvas);
    canvas.save();
    canvas.translate(0, -sin(phase).abs() * 5);
    final cup = Path()..moveTo(-25, -26)..lineTo(25, -26)..lineTo(19, 27)..lineTo(-19, 27)..close();
    canvas.drawPath(cup, _fill(const Color(0xFFD6A36A)));
    canvas.drawPath(cup, _stroke(const Color(0xFF92400E), 2));
    canvas.drawRRect(RRect.fromLTRBR(-28, -33, 28, -25, const Radius.circular(3)), _fill(const Color(0xFFFDE68A)));
    canvas.drawLine(const Offset(10, -31), const Offset(13, -50), _stroke(const Color(0xFFFB7185), 5));
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(Offset(-12 + i * 8, 15 + sin(phase * 2 + i) * 3), 4, _fill(const Color(0xFF1E293B)));
    }
    _petFace(canvas, y: -13);
    canvas.restore();
  }

  void _flyingFish(Canvas canvas, double phase) {
    canvas.save();
    canvas.translate(sin(phase) * 8, -14 + sin(phase * 2) * 5);
    canvas.drawPath(Path()..moveTo(20, -10)..lineTo(43, -27)..lineTo(39, 5)..close(), _fill(const Color(0xFF0EA5E9)));
    canvas.drawOval(const Rect.fromLTRB(-27, -26, 27, 12), _fill(const Color(0xFF38BDF8)));
    canvas.drawOval(const Rect.fromLTRB(-27, -26, 27, 12), _stroke(const Color(0xFF0284C7), 2));
    canvas.drawPath(Path()..moveTo(-6, -11)..quadraticBezierTo(6, -43, 17, -36)..lineTo(9, -6)..close(), _fill(const Color(0xFFBAE6FD)));
    canvas.drawCircle(const Offset(-16, -15), 4, _fill(Colors.white));
    canvas.drawCircle(const Offset(-17, -15), 2, _fill(_MascotPainter._navy));
    canvas.drawArc(const Rect.fromLTRB(-27, -9, -14, -2), 0, pi, false, _stroke(_MascotPainter._navy, 1.5));
    canvas.restore();
  }

  void _cheesy(Canvas canvas, double phase) {
    _petShadow(canvas);
    canvas.save();
    canvas.translate(sin(phase) * 4, 0);
    canvas.rotate(sin(phase * 2) * .12);
    for (final x in [-14.0, 14.0]) canvas.drawLine(Offset(x, 18), Offset(x, 32), _stroke(const Color(0xFF92400E), 3));
    final cheese = Path()..moveTo(-29, -18)..lineTo(29, -30)..lineTo(22, 24)..lineTo(-26, 24)..close();
    canvas.drawPath(cheese, _fill(const Color(0xFFFACC15)));
    canvas.drawPath(cheese, _stroke(const Color(0xFFEAB308), 2.5));
    for (final (x, y, r) in [(-18.0, -10.0, 4.0), (16.0, -19.0, 5.0), (13.0, 11.0, 3.0)]) canvas.drawCircle(Offset(x, y), r, _fill(const Color(0xFFF59E0B)));
    _petFace(canvas, y: -7);
    canvas.restore();
  }

  void _eggy(Canvas canvas, double phase) {
    _petShadow(canvas);
    canvas.save();
    canvas.translate(0, -sin(phase).abs() * 3);
    final egg = Path()..moveTo(0, -43)..cubicTo(-25, -43, -30, -7, -28, 10)
      ..quadraticBezierTo(-25, 29, 0, 30)..quadraticBezierTo(26, 29, 28, 10)
      ..cubicTo(30, -7, 24, -43, 0, -43)..close();
    canvas.drawPath(egg, _fill(const Color(0xFFFFFBEB)));
    canvas.drawPath(egg, _stroke(const Color(0xFFD6D3D1), 2.5));
    final surprised = mood == MascotMood.surprised ||
        (wave.value > 0 && wave.value < 1) ||
        (celebrate.value > 0 && celebrate.value < 1);
    if (surprised) {
      canvas.drawPath(Path()..moveTo(-23, -5)..lineTo(-12, -10)..lineTo(-4, -3)..lineTo(6, -10)..lineTo(16, -4)..lineTo(25, -8), _stroke(const Color(0xFF78716C), 2.5));
      for (final x in [-9.0, 9.0]) canvas.drawCircle(Offset(x, -17), 3.5, _fill(_MascotPainter._navy));
      canvas.drawOval(const Rect.fromLTRB(-4, -7, 4, 2), _fill(_MascotPainter._navy));
    } else {
      _petFace(canvas, y: -15);
    }
    canvas.restore();
  }
}
