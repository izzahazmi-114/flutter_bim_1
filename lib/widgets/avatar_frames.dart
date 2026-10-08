part of 'user_avatar.dart';

/// Drawn details keep their shape on every platform without emoji fonts.
/// All artwork fits inside the avatar's bounds and leaves its centre clear.
class _CollectibleFrame extends CustomPainter {
  const _CollectibleFrame(this.id);

  static const ids = {'candy', 'jungle', 'koi', 'arcade', 'orbit', 'dragonscale'};
  final String id;

  Paint _fill(Color color) => Paint()..color = color;
  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  Offset _around(double a, [double radius = 44]) => Offset(50 + cos(a) * radius, 50 + sin(a) * radius);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    switch (id) {
      case 'candy':
        canvas.drawCircle(const Offset(50, 50), 48, _stroke(const Color(0xFFFFE4E6), 2));
        const colors = [Color(0xFFFFF176), Color(0xFF67E8F9), Colors.white, Color(0xFFA7F3D0), Color(0xFF7C3AED)];
        for (var i = 0; i < 25; i++) {
          final a = i * 2 * pi / 25;
          final p = _around(a, i.isEven ? 42 : 46);
          final dir = Offset(cos(a + 0.8), sin(a + 0.8)) * 1.5;
          canvas.drawLine(p - dir, p + dir, _stroke(colors[i % colors.length], 1.8));
        }
      case 'jungle':
        canvas.drawCircle(const Offset(50, 50), 43.5, _stroke(const Color(0xFFBEF264), 1.2));
        for (var i = 0; i < 18; i++) {
          final a = i * 2 * pi / 18;
          canvas.save();
          final p = _around(a);
          canvas.translate(p.dx, p.dy);
          canvas.rotate(a + pi / 2);
          final leaf = Path()
            ..moveTo(-6, 0)
            ..quadraticBezierTo(0, -7, 6, 0)
            ..quadraticBezierTo(0, 5, -6, 0)
            ..close();
          canvas.drawPath(leaf, _fill(i.isEven ? const Color(0xFFA3E635) : const Color(0xFF4ADE80)));
          canvas.drawLine(const Offset(-4, 0), const Offset(4, 0), _stroke(const Color(0xFF15803D), 0.7));
          canvas.restore();
        }
      case 'koi':
        for (var i = 0; i < 8; i++) {
          canvas.drawArc(
            const Rect.fromLTRB(6, 6, 94, 94),
            i * pi / 4,
            0.28,
            false,
            _stroke(const Color(0xFFBAE6FD), 1),
          );
        }
        for (final (a, color) in [(-0.75, const Color(0xFFF97316)), (pi - 0.75, const Color(0xFFFB7185))]) {
          canvas.save();
          final p = _around(a);
          canvas.translate(p.dx, p.dy);
          canvas.rotate(a + pi / 2);
          final tail = Path()
            ..moveTo(-5, 0)
            ..lineTo(-11, -4)
            ..quadraticBezierTo(-8, 0, -11, 4)
            ..close();
          canvas.drawPath(tail, _fill(color));
          canvas.drawOval(const Rect.fromLTRB(-7, -3.6, 8, 3.6), _fill(Colors.white));
          canvas.drawOval(const Rect.fromLTRB(-3, -3.4, 2, 3.4), _fill(color));
          canvas.drawOval(const Rect.fromLTRB(3, -2.7, 6, 2.7), _fill(color));
          canvas.drawCircle(const Offset(6, -1), 0.8, _fill(const Color(0xFF0F172A)));
          canvas.restore();
        }
        for (final a in [0.5, 0.62, 3.6]) {
          canvas.drawCircle(_around(a), 1.6, _stroke(const Color(0xFFE0F2FE), 0.8));
        }
      case 'arcade':
        const colors = [Color(0xFF22D3EE), Color(0xFFE879F9), Color(0xFFFDE047)];
        for (var i = 0; i < 20; i++) {
          final a = i * pi / 10;
          final p = _around(a);
          canvas.drawRect(Rect.fromCenter(center: p, width: 4, height: 4), _fill(colors[i % 3]));
        }
        canvas.drawCircle(const Offset(50, 50), 49, _stroke(const Color(0xFF818CF8), 1));
        canvas.drawRRect(RRect.fromLTRBR(40, 84, 60, 99, const Radius.circular(3)), _fill(const Color(0xFF312E81)));
        const alien = ['0100010', '0010100', '0111110', '1101011', '1111111', '1011101', '0010100'];
        for (var y = 0; y < alien.length; y++) {
          for (var x = 0; x < alien[y].length; x++) {
            if (alien[y][x] == '1') {
              canvas.drawRect(Rect.fromLTWH(43 + x * 2, 85 + y * 1.8, 2, 1.8), _fill(const Color(0xFF67E8F9)));
            }
          }
        }
      case 'orbit':
        for (var i = 0; i < 12; i++) {
          final p = _around(i * pi / 6, i.isEven ? 43 : 46);
          canvas.drawLine(p.translate(-1.6, 0), p.translate(1.6, 0), _stroke(const Color(0xFFFEF3C7), 0.9));
          canvas.drawLine(p.translate(0, -1.6), p.translate(0, 1.6), _stroke(const Color(0xFFFEF3C7), 0.9));
        }
        final planet = _around(-0.8, 43);
        canvas.save();
        canvas.translate(planet.dx, planet.dy);
        canvas.rotate(-0.45);
        canvas.drawCircle(Offset.zero, 6, _fill(const Color(0xFFFBBF24)));
        canvas.drawOval(const Rect.fromLTRB(-11, -3, 11, 3), _stroke(const Color(0xFFFDE68A), 2));
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: 4),
          pi,
          pi,
          false,
          _stroke(const Color(0xFFF59E0B), 1.5),
        );
        canvas.restore();
      case 'dragonscale':
        for (var i = 0; i < 24; i++) {
          final a = i * pi / 12;
          final p = _around(a);
          canvas.save();
          canvas.translate(p.dx, p.dy);
          canvas.rotate(a + pi / 2);
          final scale = Path()
            ..moveTo(-4, -3)
            ..quadraticBezierTo(0, -1, 4, -3)
            ..quadraticBezierTo(4, 2, 0, 5)
            ..quadraticBezierTo(-4, 2, -4, -3)
            ..close();
          canvas.drawPath(scale, _fill(i.isEven ? const Color(0xFF34D399) : const Color(0xFF10B981)));
          canvas.drawPath(scale, _stroke(const Color(0xFFFDE68A), 0.65));
          canvas.restore();
        }
        canvas.drawCircle(const Offset(50, 50), 49.3, _stroke(const Color(0xFFFBBF24), 1));
        final gem = Path()
          ..moveTo(50, 1)
          ..lineTo(57, 8)
          ..lineTo(50, 17)
          ..lineTo(43, 8)
          ..close();
        canvas.drawPath(gem, _fill(const Color(0xFFFBBF24)));
        canvas.drawPath(gem, _stroke(const Color(0xFF92400E), 1));
        canvas.drawPath(
          Path()
            ..moveTo(50, 2)
            ..lineTo(50, 14)
            ..lineTo(44, 8)
            ..close(),
          _fill(const Color(0xFFFEF3C7)),
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CollectibleFrame oldDelegate) => oldDelegate.id != id;
}
