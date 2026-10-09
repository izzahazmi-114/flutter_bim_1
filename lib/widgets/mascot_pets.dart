part of 'mascot.dart';

/// Small companions share Bimo's drawing space and move with his steps.
extension _PetPainter on _MascotPainter {
  void _paintPet(Canvas canvas) {
    if (pet == null || pet!.isEmpty) return;
    final phase = bob.value * 2 * pi;
    final follow = _pose.travel * 0.45;
    const floatingPets = {
      'pet_ghost', 'pet_cloud', 'pet_star', 'pet_moon', 'pet_fish',
    };
    final floating = floatingPets.contains(pet);
    canvas.save();
    // Draw every companion 60% larger, while keeping the widest tails and
    // wings inside the mascot's 400 x 480 drawing area.
    canvas.translate(302 + follow, pet == 'pet_bird' ? 312.0 : floating ? 386.0 : 410.0);
    canvas.scale(1.6);
    switch (pet) {
      case 'pet_cat':
        _cat(canvas, phase);
      case 'pet_bird':
        _bird(canvas, phase);
      case 'pet_robot':
        _robot(canvas, phase);
      case 'pet_bunny':
        _bunny(canvas, phase);
      case 'pet_panda':
        _panda(canvas, phase);
      case 'pet_fox':
        _fox(canvas, phase);
      case 'pet_penguin':
        _penguin(canvas, phase);
      case 'pet_frog':
        _frog(canvas, phase);
      case 'pet_duck':
        _duck(canvas, phase);
      case 'pet_dragon':
        this._miniDragon(canvas, phase);
      case 'pet_ghost':
        this._booGhost(canvas, phase);
      case 'pet_unicorn':
        this._tinyUnicorn(canvas, phase);
      case 'pet_cloud':
        this._cloudy(canvas, phase);
      case 'pet_flame':
        this._flamey(canvas, phase);
      case 'pet_star':
        this._starry(canvas, phase);
      case 'pet_moon':
        this._luna(canvas, phase);
      case 'pet_mushroom':
        this._mushie(canvas, phase);
      case 'pet_blob':
        this._blobbo(canvas, phase);
      case 'pet_potato':
        this._potato(canvas, phase);
      case 'pet_toast':
        this._toastie(canvas, phase);
      case 'pet_boba':
        this._boba(canvas, phase);
      case 'pet_fish':
        this._flyingFish(canvas, phase);
      case 'pet_cheese':
        this._cheesy(canvas, phase);
      case 'pet_egg':
        this._eggy(canvas, phase);
    }
    canvas.restore();
  }

  void _cat(Canvas canvas, double phase) {
    const fur = Color(0xFFFFC078);
    const edge = Color(0xFF9A4D25);
    canvas.drawOval(const Rect.fromLTRB(-33, 24, 42, 33), _fill(_MascotPainter._navy.withValues(alpha: 0.12)));
    canvas.save();
    canvas.translate(0, sin(phase) * 2);
    final tail = Path()
      ..moveTo(23, 9)
      ..cubicTo(49, 19, 55, -11 + sin(phase) * 5, 44, -17 + sin(phase) * 5);
    canvas.drawPath(tail, _stroke(edge, 12));
    canvas.drawPath(tail, _stroke(fur, 8));
    canvas.drawOval(const Rect.fromLTRB(-22, -2, 28, 29), _fill(fur));
    canvas.drawOval(const Rect.fromLTRB(-22, -2, 28, 29), _stroke(edge, 3));
    for (final x in [-13.0, 17.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 25), width: 16, height: 8), _fill(fur));
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 25), width: 16, height: 8), _stroke(edge, 2));
    }
    for (final side in [-1.0, 1.0]) {
      final ear = Path()
        ..moveTo(side * 8, -26)
        ..lineTo(side * 23, -42)
        ..lineTo(side * 26, -13)
        ..close();
      canvas.drawPath(ear, _fill(fur));
      canvas.drawPath(ear, _stroke(edge, 3));
      canvas.drawPath(
        Path()..moveTo(side * 15, -27)..lineTo(side * 22, -35)..lineTo(side * 23, -21)..close(),
        _fill(const Color(0xFFFDA4AF)),
      );
    }
    canvas.drawCircle(const Offset(1, -16), 25, _fill(fur));
    canvas.drawCircle(const Offset(1, -16), 25, _stroke(edge, 3));
    for (final x in [-9.0, 11.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, -18), width: 6, height: 9), _fill(_MascotPainter._navy));
    }
    canvas.drawPath(
      Path()..moveTo(-3, -8)..lineTo(5, -8)..lineTo(1, -3)..close(),
      _fill(const Color(0xFFE8798B)),
    );
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(Offset(1 + side * 6, -5), Offset(1 + side * 29, -10), _stroke(edge, 1.5));
      canvas.drawLine(Offset(1 + side * 6, -2), Offset(1 + side * 29, 1), _stroke(edge, 1.5));
    }
    canvas.restore();
  }

  void _bird(Canvas canvas, double phase) {
    const blue = Color(0xFF60A5FA);
    const edge = Color(0xFF1D4ED8);
    canvas.save();
    canvas.translate(0, sin(phase * 1.5) * 7);
    canvas.drawPath(
      Path()..moveTo(19, 7)..quadraticBezierTo(36, 6, 42, 17)..quadraticBezierTo(25, 20, 13, 14)..close(),
      _fill(edge),
    );
    final flap = sin(phase * 3) * 12;
    canvas.drawPath(
      Path()..moveTo(-2, 4)..quadraticBezierTo(-26, -22 - flap, -31, -9 - flap)..quadraticBezierTo(-27, 13, -7, 18)..close(),
      _fill(const Color(0xFF93C5FD)),
    );
    canvas.drawOval(const Rect.fromLTRB(-24, -18, 25, 25), _fill(blue));
    canvas.drawOval(const Rect.fromLTRB(-24, -18, 25, 25), _stroke(edge, 3));
    canvas.drawPath(
      Path()..moveTo(1, 4)..quadraticBezierTo(25, -22 + flap, 30, -6 + flap)..quadraticBezierTo(24, 13, 4, 18)..close(),
      _fill(const Color(0xFFBFDBFE)),
    );
    canvas.drawCircle(const Offset(7, -13), 5, _fill(Colors.white));
    canvas.drawCircle(const Offset(8, -13), 2.5, _fill(_MascotPainter._navy));
    canvas.drawPath(Path()..moveTo(22, -7)..lineTo(38, -2)..lineTo(22, 3)..close(), _fill(const Color(0xFFF59E0B)));
    for (final x in [-5.0, 8.0]) {
      canvas.drawLine(Offset(x, 23), Offset(x, 30), _stroke(const Color(0xFFF59E0B), 2));
    }
    canvas.restore();
  }

  void _robot(Canvas canvas, double phase) {
    const steel = Color(0xFFCBD5E1);
    const edge = Color(0xFF475569);
    canvas.drawOval(const Rect.fromLTRB(-30, 24, 36, 33), _fill(_MascotPainter._navy.withValues(alpha: 0.12)));
    canvas.save();
    canvas.translate(0, sin(phase * 2) * 2);
    canvas.drawLine(const Offset(1, -35), const Offset(1, -47), _stroke(edge, 4));
    canvas.drawCircle(const Offset(1, -49), 6, _fill(const Color(0xFFFACC15)));
    final body = RRect.fromLTRBR(-23, -26, 25, 24, const Radius.circular(10));
    canvas.drawRRect(body, _fill(steel));
    canvas.drawRRect(body, _stroke(edge, 3));
    canvas.drawRRect(RRect.fromLTRBR(-18, -20, 20, 4, const Radius.circular(6)), _fill(const Color(0xFF1E293B)));
    for (final x in [-9.0, 10.0]) {
      canvas.drawCircle(Offset(x, -8), 5, _fill(const Color(0xFF22D3EE)));
      canvas.drawCircle(Offset(x - 1, -10), 1.5, _fill(Colors.white));
    }
    canvas.drawLine(const Offset(-5, 10), const Offset(8, 10), _stroke(edge, 2));
    for (final side in [-1.0, 1.0]) {
      canvas.drawRRect(
        RRect.fromLTRBR(side < 0 ? -32 : 25, -12, side < 0 ? -23 : 34, 13, const Radius.circular(4)),
        _fill(const Color(0xFF94A3B8)),
      );
    }
    canvas.drawOval(const Rect.fromLTRB(-20, 19, 22, 35), _fill(edge));
    canvas.drawCircle(const Offset(1, 27), 4, _fill(const Color(0xFF22D3EE)));
    canvas.restore();
  }

  void _bunny(Canvas canvas, double phase) {
    const fur = Color(0xFFF8F4EA);
    const edge = Color(0xFF8B7E79);
    const pink = Color(0xFFF9A8D4);
    final hop = pow(max(0.0, sin(phase)), 2).toDouble() * 14;
    canvas.drawOval(const Rect.fromLTRB(-31, 25, 37, 32), _fill(_MascotPainter._navy.withValues(alpha: .12)));
    canvas.save();
    canvas.translate(0, -hop);
    canvas.drawOval(const Rect.fromLTRB(-26, -3, 27, 28), _fill(fur));
    canvas.drawOval(const Rect.fromLTRB(-26, -3, 27, 28), _stroke(edge, 2.5));
    canvas.drawCircle(const Offset(29, 14), 8, _fill(fur));
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(side * 13, -33);
      canvas.rotate(side * (.22 + sin(phase) * .17));
      canvas.drawOval(const Rect.fromLTRB(-8, -31, 8, 8), _fill(fur));
      canvas.drawOval(const Rect.fromLTRB(-8, -31, 8, 8), _stroke(edge, 2));
      canvas.drawOval(const Rect.fromLTRB(-4, -25, 4, 4), _fill(pink));
      canvas.restore();
    }
    canvas.drawCircle(const Offset(-3, -19), 22, _fill(fur));
    canvas.drawCircle(const Offset(-3, -19), 22, _stroke(edge, 2.5));
    for (final x in [-12.0, 6.0]) canvas.drawOval(Rect.fromCenter(center: Offset(x, -21), width: 5, height: 8), _fill(_MascotPainter._navy));
    canvas.drawCircle(const Offset(-3, -11), 3.5, _fill(pink));
    canvas.drawArc(const Rect.fromLTRB(-10, -11, 4, -4), .2, 2.7, false, _stroke(edge, 1.5));
    for (final x in [-15.0, 13.0]) canvas.drawOval(Rect.fromCenter(center: Offset(x, 25), width: 17, height: 7), _fill(fur));
    canvas.restore();
  }

  void _panda(Canvas canvas, double phase) {
    const white = Color(0xFFF8FAFC);
    const black = Color(0xFF1E293B);
    canvas.drawOval(const Rect.fromLTRB(-33, 25, 35, 33), _fill(_MascotPainter._navy.withValues(alpha: .12)));
    canvas.save();
    canvas.translate(sin(phase) * 6, -4);
    canvas.rotate(sin(phase) * .65);
    canvas.drawOval(const Rect.fromLTRB(-28, -4, 29, 31), _fill(white));
    canvas.drawOval(const Rect.fromLTRB(-28, -4, 29, 31), _stroke(black, 3));
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(side * 23, 18), width: 17, height: 15), _fill(black));
      canvas.drawCircle(Offset(side * 18, -36), 11, _fill(black));
    }
    canvas.drawCircle(const Offset(0, -20), 25, _fill(white));
    canvas.drawCircle(const Offset(0, -20), 25, _stroke(black, 2.5));
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(side * 11, -22), width: 13, height: 17), _fill(black));
      canvas.drawCircle(Offset(side * 11, -23), 2.5, _fill(Colors.white));
    }
    canvas.drawOval(const Rect.fromLTRB(-5, -13, 5, -7), _fill(black));
    canvas.drawArc(const Rect.fromLTRB(-9, -9, 9, 0), .1, 2.9, false, _stroke(black, 1.7));
    canvas.restore();
  }

  void _fox(Canvas canvas, double phase) {
    const orange = Color(0xFFF97316);
    const cream = Color(0xFFFFF7ED);
    const edge = Color(0xFF9A3412);
    canvas.drawOval(const Rect.fromLTRB(-37, 25, 39, 33), _fill(_MascotPainter._navy.withValues(alpha: .12)));
    canvas.save();
    canvas.translate(sin(phase) * 5, -sin(phase * 2).abs() * 3);
    final wag = sin(phase * 2) * 10;
    final tail = Path()
      ..moveTo(20, 7)
      ..quadraticBezierTo(60, -25 + wag, 47, -34 + wag)
      ..quadraticBezierTo(55, -5 + wag, 22, 22)
      ..close();
    canvas.drawPath(tail, _fill(orange));
    canvas.drawPath(tail, _stroke(edge, 2));
    canvas.drawPath(Path()..moveTo(47, -34 + wag)..quadraticBezierTo(52, -20 + wag, 39, -15 + wag)..close(), _fill(cream));
    canvas.drawOval(const Rect.fromLTRB(-23, 0, 26, 29), _fill(orange));
    canvas.drawOval(const Rect.fromLTRB(-23, 0, 26, 29), _stroke(edge, 2));
    for (final side in [-1.0, 1.0]) {
      final ear = Path()..moveTo(side * 9, -33)..lineTo(side * 23, -51)..lineTo(side * 24, -18)..close();
      canvas.drawPath(ear, _fill(orange));
      canvas.drawPath(ear, _stroke(edge, 2));
    }
    canvas.drawCircle(const Offset(0, -17), 23, _fill(orange));
    canvas.drawCircle(const Offset(0, -17), 23, _stroke(edge, 2.5));
    canvas.drawPath(Path()..moveTo(-20, -10)..quadraticBezierTo(0, 8, 20, -10)..quadraticBezierTo(0, 1, -20, -10)..close(), _fill(cream));
    for (final x in [-9.0, 9.0]) canvas.drawCircle(Offset(x, -21), 3, _fill(_MascotPainter._navy));
    canvas.drawCircle(const Offset(0, -8), 3.5, _fill(_MascotPainter._navy));
    for (final x in [-14.0, 15.0]) canvas.drawOval(Rect.fromCenter(center: Offset(x, 26), width: 12, height: 7), _fill(edge));
    canvas.restore();
  }

  void _penguin(Canvas canvas, double phase) {
    const dark = Color(0xFF1E293B);
    const white = Color(0xFFF8FAFC);
    const orange = Color(0xFFF59E0B);
    canvas.drawOval(const Rect.fromLTRB(-35, 26, 36, 33), _fill(const Color(0xFF67E8F9).withValues(alpha: .55)));
    canvas.save();
    canvas.translate(sin(phase) * 8, sin(phase * 2) * 2);
    canvas.rotate(.22 + sin(phase) * .12);
    canvas.drawOval(const Rect.fromLTRB(-28, -16, 31, 24), _fill(dark));
    canvas.drawOval(const Rect.fromLTRB(-28, -16, 31, 24), _stroke(const Color(0xFF0F172A), 2));
    canvas.drawOval(const Rect.fromLTRB(-20, -10, 23, 23), _fill(white));
    canvas.drawPath(Path()..moveTo(-17, 0)..quadraticBezierTo(-43, -16, -35, 12)..lineTo(-16, 15)..close(), _fill(dark));
    canvas.drawCircle(const Offset(16, -22), 20, _fill(dark));
    canvas.drawOval(const Rect.fromLTRB(4, -27, 29, -8), _fill(white));
    canvas.drawCircle(const Offset(18, -24), 3, _fill(Colors.white));
    canvas.drawCircle(const Offset(19, -24), 1.5, _fill(dark));
    canvas.drawPath(Path()..moveTo(33, -18)..lineTo(46, -13)..lineTo(32, -8)..close(), _fill(orange));
    canvas.drawOval(const Rect.fromLTRB(-20, 20, -2, 27), _fill(orange));
    canvas.restore();
  }

  void _frog(Canvas canvas, double phase) {
    const green = Color(0xFF4ADE80);
    const edge = Color(0xFF15803D);
    final jump = pow(max(0.0, sin(phase)), 2).toDouble() * 12;
    canvas.drawOval(const Rect.fromLTRB(-30, 26, 35, 33), _fill(_MascotPainter._navy.withValues(alpha: .12)));
    canvas.save();
    canvas.translate(0, -jump);
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(side * 23, 20), width: 22, height: 16), _fill(green));
    }
    canvas.drawOval(const Rect.fromLTRB(-27, -13, 29, 28), _fill(green));
    canvas.drawOval(const Rect.fromLTRB(-27, -13, 29, 28), _stroke(edge, 2.5));
    for (final side in [-1.0, 1.0]) {
      canvas.drawCircle(Offset(side * 16, -16), 12, _fill(green));
      canvas.drawCircle(Offset(side * 16, -16), 8, _fill(Colors.white));
      canvas.drawCircle(Offset(side * 15, -17), 3, _fill(_MascotPainter._navy));
    }
    canvas.drawArc(const Rect.fromLTRB(-14, -4, 16, 13), .1, 2.9, false, _stroke(edge, 2));
    if (sin(phase) > .65) canvas.drawLine(const Offset(8, 7), const Offset(42, -21), _stroke(const Color(0xFFF472B6), 3));
    canvas.restore();
    canvas.drawCircle(Offset(48, -24 + sin(phase * 2) * 3), 3, _fill(_MascotPainter._navy));
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(48 + side * 4, -28 + sin(phase * 2) * 3), width: 5, height: 4), _fill(const Color(0xFFBAE6FD)));
    }
  }

  void _duck(Canvas canvas, double phase) {
    const yellow = Color(0xFFFDE047);
    const edge = Color(0xFFCA8A04);
    const orange = Color(0xFFFB923C);
    canvas.drawOval(const Rect.fromLTRB(-33, 26, 35, 33), _fill(_MascotPainter._navy.withValues(alpha: .12)));
    canvas.save();
    canvas.translate(sin(phase) * 5, 0);
    canvas.rotate(sin(phase) * .12);
    canvas.drawPath(Path()..moveTo(18, 7)..lineTo(35, -3)..lineTo(32, 17)..close(), _fill(yellow));
    canvas.drawOval(const Rect.fromLTRB(-28, -1, 27, 27), _fill(yellow));
    canvas.drawOval(const Rect.fromLTRB(-28, -1, 27, 27), _stroke(edge, 2));
    canvas.drawOval(const Rect.fromLTRB(-12, 6, 14, 20), _fill(const Color(0xFFFEF08A)));
    canvas.drawCircle(const Offset(-11, -18), 22, _fill(yellow));
    canvas.drawCircle(const Offset(-11, -18), 22, _stroke(edge, 2));
    canvas.drawCircle(const Offset(-18, -22), 3, _fill(_MascotPainter._navy));
    canvas.drawPath(Path()..moveTo(-31, -13)..lineTo(-47, -8)..lineTo(-30, -4)..close(), _fill(orange));
    for (final x in [-12.0, 12.0]) {
      canvas.drawLine(Offset(x, 25), Offset(x, 31), _stroke(orange, 2));
      canvas.drawOval(Rect.fromCenter(center: Offset(x - 3, 32), width: 15, height: 5), _fill(orange));
    }
    canvas.restore();
  }
}
