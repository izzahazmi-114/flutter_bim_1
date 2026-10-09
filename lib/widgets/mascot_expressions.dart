part of 'mascot.dart';

/// Shop expressions are complete faces, drawn over Bimo's usual calm face.
extension _CollectibleExpressions on _MascotPainter {
  static const _ink = Color(0xFF0F172A);
  static const _pink = Color(0xFFFB7185);
  static const _blue = Color(0xFF38BDF8);

  bool _drawCollectibleExpression(Canvas canvas, String id) {
    final phase = bob.value * 2 * pi;
    final sway = sin(phase);
    switch (id) {
      case 'expr_crazy':
        _shopEye(canvas, 168, 276, width: 47, height: 53, pupilX: -5 + sway * 6);
        _shopEye(canvas, 234, 280, width: 27, height: 32, pupilX: 5 - sway * 4);
        _shopTongue(canvas, centerX: 204, top: 311, length: 43 + sway * 4, sway: sway * 5);
      case 'expr_cheeky':
        _shopWink(canvas, 168 + sway * 2);
        _shopEye(canvas, 234, 276, pupilX: 7 - sway * 3);
        _shopTongue(canvas, centerX: 201, top: 314, length: 37 + sway * 3, sway: sway * 4);
      case 'expr_dizzy':
        _shopEye(canvas, 168, 274, width: 38, height: 42, pupilX: -7 + sway * 5);
        canvas.drawArc(const Rect.fromLTRB(218, 255, 251, 292), -1.2 + phase, 4.8, false, _stroke(_ink, 4));
        canvas.drawCircle(Offset(234 + sin(phase) * 4, 273 + cos(phase) * 4), 4, _fill(_ink));
        _arc2(canvas, 178, 322 + sway * 2, 196, 339, 211, 316 + sway * 2, 5);
        _arc2(canvas, 211, 316, 221, 308, 227, 321, 5);
      case 'expr_xeyes':
        _shopX(canvas, 168, 276, tilt: sway * 0.08);
        _shopX(canvas, 234, 276, tilt: -sway * 0.08);
        _shopOpenMouth(canvas, 201, 325, 31, 39 + sway * 5);
      case 'expr_nerd':
        _shopBrow(canvas, 168, high: true, lift: sway * 5);
        _shopBrow(canvas, 234, high: true, lift: -sway * 5);
        _shopEye(canvas, 168, 278, pupilX: 2);
        _shopEye(canvas, 234, 278, pupilX: -2);
        canvas.save();
        canvas.translate(0, sway * 4);
        _shopGrin(canvas, teeth: true, buckTeeth: true);
        canvas.restore();
      case 'expr_puppy':
        _shopBrow(canvas, 168, worried: true, lift: sway * 2);
        _shopBrow(canvas, 234, worried: true, lift: sway * 2);
        _shopEye(canvas, 168, 282, width: 48, height: 58, pupilX: 1, pupilY: 4, pupilRadius: 14);
        _shopEye(canvas, 234, 282, width: 48, height: 58, pupilX: -1, pupilY: 4, pupilRadius: 14);
        for (final x in [151.0, 217.0]) {
          canvas.drawOval(Rect.fromCenter(center: Offset(x, 266), width: 8, height: 13), _fill(Colors.white));
        }
        for (final x in [183.0, 249.0]) {
          canvas.drawOval(Rect.fromCenter(center: Offset(x, 304 + sway * 3), width: 7, height: 11), _fill(_blue));
        }
        _shopOpenMouth(canvas, 201, 332, 12, 11);
      case 'expr_sus':
        _shopBrow(canvas, 168, high: true, lift: sway * 4);
        canvas.drawLine(const Offset(218, 253), const Offset(251, 259), _stroke(_ink, 5));
        _shopEye(canvas, 168, 280, pupilX: 7 + sway * 3, lid: 0.4);
        _shopEye(canvas, 234, 280, pupilX: 7 + sway * 3, lid: 0.65);
        _arc2(canvas, 184, 324, 213, 333, 221, 315, 5);
      case 'expr_deadpan':
        final flatY = 277 + max(0.0, sway) * 4;
        canvas.drawLine(Offset(150, flatY), Offset(185, flatY), _stroke(_ink, 6));
        canvas.drawLine(Offset(217, flatY), Offset(252, flatY), _stroke(_ink, 6));
        canvas.drawLine(Offset(183 + sway * 6, 326), Offset(219 + sway * 6, 326), _stroke(_ink, 5));
      case 'expr_drool':
        _shopEye(canvas, 168, 279, lid: 0.65);
        _shopEye(canvas, 234, 279, lid: 0.65);
        _shopOpenMouth(canvas, 201, 326, 26, 23);
        canvas.save();
        canvas.translate(0, sway * 4);
        canvas.drawPath(
          Path()..moveTo(212, 331)..quadraticBezierTo(228, 346, 216, 361)..quadraticBezierTo(207, 353, 212, 331)..close(),
          _fill(_blue),
        );
        canvas.restore();
      case 'expr_drama':
        _shopBrow(canvas, 168, worried: true);
        _shopBrow(canvas, 234, worried: true);
        _shopWink(canvas, 168, down: true);
        _shopWink(canvas, 234, down: true);
        for (final side in [-1.0, 1.0]) {
          final x = 201 + side * 33;
          final stream = 8 * (0.5 + 0.5 * sin(phase + side));
          canvas.drawPath(
            Path()..moveTo(x, 283)..quadraticBezierTo(x + side * 6, 312, x + side * 40, 347 + stream)
              ..quadraticBezierTo(x + side * 28, 348 + stream, x + side * 8, 325)..close(),
            _fill(_blue),
          );
          canvas.drawCircle(Offset(x + side * 46, 351 + stream), 5, _fill(_blue));
        }
        _shopOpenMouth(canvas, 201, 328, 28, 32 + sway * 3);
      case 'expr_evil':
        canvas.drawLine(const Offset(148, 249), const Offset(183, 262), _stroke(_ink, 6));
        canvas.drawLine(const Offset(219, 262), const Offset(254, 249), _stroke(_ink, 6));
        _shopEye(canvas, 168, 278, pupilX: 7, lid: 0.61 + sway * 0.07);
        _shopEye(canvas, 234, 278, pupilX: -7, lid: 0.61 + sway * 0.07);
        canvas.save();
        canvas.translate(0, sway * 4);
        _shopGrin(canvas, teeth: true);
        canvas.restore();
      case 'expr_melting':
        for (final (x, bottom) in [(154.0, 356.0), (221.0, 369.0), (258.0, 348.0)]) {
          final drip = 4 * sin(phase + x / 30);
          canvas.drawPath(
            Path()..moveTo(x - 8, 306)..lineTo(x + 8, 306)..lineTo(x + 7, bottom + drip - 8)
              ..quadraticBezierTo(x, bottom + drip + 8, x - 7, bottom + drip - 8)..close(),
            _fill(_look.fill),
          );
        }
        _shopEye(canvas, 168, 300 + sway * 4, width: 34, height: 38, pupilY: 8, lid: 0.25);
        _shopEye(canvas, 234, 310 + sway * 5, width: 34, height: 38, pupilY: 8, lid: 0.25);
        _arc2(canvas, 185, 347 + sway * 3, 206, 369 + sway * 3, 224, 349 + sway * 3, 5);
      case 'expr_awkward':
        _shopBrow(canvas, 168, worried: true);
        _shopBrow(canvas, 234, worried: true);
        _shopEye(canvas, 168, 277, pupilX: 3 + sway * 4, pupilRadius: 6);
        _shopEye(canvas, 234, 277, pupilX: 3 - sway * 4, pupilRadius: 6);
        canvas.save();
        canvas.translate(sway * 2, 0);
        _shopGrin(canvas, teeth: true, wide: true);
        canvas.restore();
      case 'expr_eyeroll':
        final lookUp = -5 - 8 * (0.5 + 0.5 * sin(phase));
        _shopEye(canvas, 168, 277, pupilY: lookUp);
        _shopEye(canvas, 234, 277, pupilY: lookUp);
        canvas.drawLine(const Offset(187, 325), const Offset(218, 325), _stroke(_ink, 5));
      case 'expr_fish':
        for (final x in [151.0, 251.0]) {
          canvas.drawOval(Rect.fromCenter(center: Offset(x, 311), width: 43 + sway * 4, height: 33 + sway * 3),
              _fill(const Color(0xFFFDA4AF)));
        }
        _shopEye(canvas, 168, 277, pupilX: 0);
        _shopEye(canvas, 234, 277, pupilX: 0);
        canvas.drawOval(Rect.fromCenter(center: const Offset(201, 325), width: 32 - sway * 4, height: 26 + sway * 4),
            _fill(_pink));
        canvas.drawOval(Rect.fromCenter(center: const Offset(201, 325), width: 24 - sway * 3, height: 18 + sway * 3),
            _fill(_ink));
      case 'expr_bleh':
        _shopWink(canvas, 168);
        _shopWink(canvas, 234);
        _shopTongue(canvas, centerX: 201, top: 310, length: 51 + sway * 5, sway: sway * 4);
      case 'expr_shocked':
        final wobble = sin(bob.value * 8 * pi) * 3;
        _shopEye(canvas, 168 - wobble, 275 + wobble, width: 40, height: 49, pupilRadius: 7);
        _shopEye(canvas, 234 + wobble, 275 - wobble, width: 40, height: 49, pupilRadius: 7);
        _shopBrow(canvas, 168, high: true);
        _shopBrow(canvas, 234, high: true);
        _shopOpenMouth(canvas, 201, 326, 40 + sway * 3, 52 + sway * 5);
      case 'expr_disguise':
        canvas.drawLine(Offset(146, 246 + sway * 4), Offset(185, 254 + sway * 4), _stroke(_ink, 8));
        canvas.drawLine(Offset(217, 254 - sway * 4), Offset(256, 246 - sway * 4), _stroke(_ink, 8));
        _shopEye(canvas, 168, 275, pupilX: 3);
        _shopEye(canvas, 234, 275, pupilX: 3);
        canvas.drawOval(Rect.fromLTRB(182, 286 + sway * 2, 220, 314 + sway * 2), _fill(const Color(0xFFFBBF24)));
        canvas.drawOval(Rect.fromLTRB(182, 286 + sway * 2, 220, 314 + sway * 2), _stroke(_ink, 3));
        for (final side in [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(0, sway * 4);
          canvas.drawPath(
            Path()..moveTo(201, 313)..quadraticBezierTo(201 + side * 18, 303, 201 + side * 35, 316)
              ..quadraticBezierTo(201 + side * 26, 336, 201, 321)..close(),
            _fill(_ink),
          );
          canvas.restore();
        }
        _arc(canvas, 185, 337, 201, 345, 217, 4);
      default:
        return false;
    }
    return true;
  }

  void _shopEye(
    Canvas canvas,
    double x,
    double y, {
    double width = 34,
    double height = 42,
    double pupilX = 3,
    double pupilY = 3,
    double pupilRadius = 9,
    double lid = 0,
  }) {
    if (blink.value > 0.8) {
      canvas.drawLine(Offset(x - width / 2, y), Offset(x + width / 2, y), _stroke(_ink, 5));
      return;
    }
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(1, max(0.2, 1 - blink.value));
    final eye = Rect.fromCenter(center: Offset.zero, width: width, height: height);
    canvas.drawOval(eye, _fill(Colors.white));
    canvas.drawOval(eye, _stroke(_ink, 4));
    canvas.drawCircle(Offset(pupilX, pupilY), pupilRadius, _fill(_ink));
    canvas.drawCircle(Offset(pupilX + 3, pupilY - 4), max(2.0, pupilRadius * 0.32), _fill(Colors.white));
    if (lid > 0) {
      canvas.drawPath(
        Path()..moveTo(-width / 2, -height / 2)..quadraticBezierTo(0, -height / 2 + height * lid, width / 2, -height / 2)
          ..close(),
        _fill(_look.fill),
      );
      canvas.drawLine(Offset(-width / 2, -height / 2 + height * lid * 0.45),
          Offset(width / 2, -height / 2 + height * lid * 0.45), _stroke(_ink, 3));
    }
    canvas.restore();
  }

  void _shopWink(Canvas canvas, double x, {bool down = false}) {
    _arc(canvas, x - 17, 278, x, down ? 288 : 261, x + 17, 6);
  }

  void _shopX(Canvas canvas, double x, double y, {double tilt = 0}) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(tilt);
    canvas.translate(-x, -y);
    canvas.drawLine(Offset(x - 15, y - 15), Offset(x + 15, y + 15), _stroke(_ink, 7));
    canvas.drawLine(Offset(x + 15, y - 15), Offset(x - 15, y + 15), _stroke(_ink, 7));
    canvas.restore();
  }

  void _shopBrow(Canvas canvas, double x, {bool high = false, bool worried = false, double lift = 0}) {
    final y = (high ? 233.0 : 247.0) - lift;
    _arc2(canvas, x - 17, y + (worried ? 5 : 0), x, y - (high ? 9 : 5), x + 17,
        y + (worried ? -3 : 0), 5);
  }

  void _shopOpenMouth(Canvas canvas, double x, double y, double width, double height) {
    canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: width, height: height), _fill(_ink));
    canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: width, height: height), _stroke(_ink, 3));
    canvas.drawOval(Rect.fromCenter(center: Offset(x, y + height * 0.24), width: width * 0.55, height: height * 0.25),
        _fill(_pink));
  }

  void _shopTongue(Canvas canvas, {required double centerX, required double top, required double length, double sway = 0}) {
    _shopOpenMouth(canvas, centerX, top + 10, 32, 25);
    final tongue = RRect.fromLTRBR(centerX - 12, top + 13, centerX + 12 + sway, top + length,
        const Radius.circular(11));
    canvas.drawRRect(tongue, _fill(_pink));
    canvas.drawRRect(tongue, _stroke(const Color(0xFFBE123C), 3));
    canvas.drawLine(Offset(centerX, top + 24), Offset(centerX + sway * 0.6, top + length - 8),
        _stroke(const Color(0xFFBE123C), 2));
  }

  void _shopGrin(Canvas canvas, {bool teeth = false, bool buckTeeth = false, bool wide = false}) {
    final left = wide ? 170.0 : 179.0;
    final right = wide ? 232.0 : 223.0;
    final mouth = Path()..moveTo(left, 312)..quadraticBezierTo(201, 355, right, 312)..close();
    canvas.drawPath(mouth, _fill(_ink));
    canvas.drawPath(mouth, _stroke(_ink, 4));
    if (!teeth) return;
    final white = Path()..moveTo(left + 4, 314)..quadraticBezierTo(201, 327, right - 4, 314)
      ..quadraticBezierTo(201, wide ? 342 : 335, left + 4, 314)..close();
    canvas.drawPath(white, _fill(Colors.white));
    if (buckTeeth) {
      for (final x in [191.0, 201.0]) {
        canvas.drawRRect(RRect.fromLTRBR(x, 318, x + 10, 339, const Radius.circular(2)), _fill(Colors.white));
        canvas.drawLine(Offset(x, 319), Offset(x, 335), _stroke(_ink, 1.5));
      }
    } else {
      for (final x in [185.0, 201.0, 217.0]) {
        canvas.drawLine(Offset(x, 319), Offset(x, wide ? 339 : 330), _stroke(_ink, 1.5));
      }
    }
  }
}
