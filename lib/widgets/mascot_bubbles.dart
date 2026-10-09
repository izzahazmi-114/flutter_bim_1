part of 'mascot.dart';

/// A full-size sample of a speech bubble pack for its shop card.
class BubblePreview extends StatelessWidget {
  const BubblePreview({super.key, required this.packId, required this.word});

  final String packId;
  final String word;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(136, 80),
    painter: _BubblePreviewPainter(packId, word),
  );
}

class _BubblePreviewPainter extends CustomPainter {
  const _BubblePreviewPainter(this.packId, this.word);

  final String packId;
  final String word;

  @override
  void paint(Canvas canvas, Size size) => _drawBubblePack(canvas, Offset.zero & size, packId, word);

  @override
  bool shouldRepaint(_BubblePreviewPainter old) => old.packId != packId || old.word != word;
}

extension _MascotSpeechBubble on _MascotPainter {
  void _paintSpeechBubble(Canvas canvas) {
    if (bubbleId == null || bubbleWord == null ||
        (!bubbleStill && (bubble.value <= 0 || bubble.value >= 1))) {
      return;
    }
    const rect = Rect.fromLTWH(205, 14, 180, 110);
    final progress = bubbleStill ? 0.5 : bubble.value;
    final alpha = bubbleStill ? 1.0 : (progress < 0.12 ? progress / 0.12 :
        progress > 0.82 ? (1 - progress) / 0.18 : 1.0);
    final scale = bubbleStill ? 1.0 : Curves.easeOutBack.transform(min(1.0, progress / 0.25));
    canvas.save();
    canvas.saveLayer(rect.inflate(14), Paint()..color = Colors.white.withValues(alpha: alpha.clamp(0.0, 1.0).toDouble()));
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.scale(scale);
    canvas.translate(-rect.center.dx, -rect.center.dy);
    _drawBubblePack(canvas, rect, bubbleId!, bubbleWord!);
    canvas.restore();
    canvas.restore();
  }
}

void _drawBubblePack(Canvas canvas, Rect rect, String id, String word) {
  canvas.save();
  canvas.translate(rect.left, rect.top);
  canvas.scale(rect.width / 180, rect.height / 105);
  Paint fill(Color c) => Paint()..color = c;
  Paint stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeJoin = StrokeJoin.round;

  Color ink = const Color(0xFF172554);
  Color textColor = ink;
  switch (id) {
    case 'bubble_comic':
      final burst = Path();
      for (var i = 0; i < 24; i++) {
        final angle = -pi / 2 + i * pi / 12;
        final radiusX = i.isEven ? 82.0 : 69.0;
        final radiusY = i.isEven ? 43.0 : 34.0;
        final x = 90 + cos(angle) * radiusX;
        final y = 49 + sin(angle) * radiusY;
        i == 0 ? burst.moveTo(x, y) : burst.lineTo(x, y);
      }
      burst.close();
      canvas.drawPath(burst.shift(const Offset(3, 4)), fill(const Color(0x660F172A)));
      canvas.drawPath(burst, fill(const Color(0xFFFDE047)));
      canvas.drawPath(burst, stroke(const Color(0xFFDC2626), 5));
      textColor = const Color(0xFF991B1B);
    case 'bubble_pixel':
      final pixel = Path()
        ..moveTo(20, 13)..lineTo(153, 13)..lineTo(153, 21)..lineTo(166, 21)
        ..lineTo(166, 73)..lineTo(153, 73)..lineTo(153, 85)
        ..lineTo(63, 85)..lineTo(48, 101)..lineTo(48, 85)
        ..lineTo(20, 85)..lineTo(20, 73)..lineTo(12, 73)
        ..lineTo(12, 21)..lineTo(20, 21)..close();
      canvas.drawPath(pixel.shift(const Offset(4, 4)), fill(const Color(0x660F172A)));
      canvas.drawPath(pixel, fill(const Color(0xFF312E81)));
      canvas.drawPath(pixel, stroke(const Color(0xFF67E8F9), 5));
      for (final x in [28.0, 140.0]) {
        canvas.drawRect(Rect.fromLTWH(x, 29, 8, 8), fill(const Color(0xFFFB7185)));
      }
      textColor = Colors.white;
    case 'bubble_cloud':
      canvas.drawOval(const Rect.fromLTRB(30, 79, 48, 94), fill(const Color(0xFFE0F2FE)));
      canvas.drawCircle(const Offset(18, 99), 5, fill(const Color(0xFFE0F2FE)));
      for (final (x, y, radius) in [
        (45.0, 51.0, 34.0), (78.0, 35.0, 37.0),
        (117.0, 39.0, 35.0), (144.0, 55.0, 30.0),
      ]) {
        canvas.drawCircle(Offset(x, y), radius, fill(const Color(0xFFF8FDFF)));
        canvas.drawCircle(Offset(x, y), radius, stroke(const Color(0xFF93C5FD), 2));
      }
      canvas.drawRRect(RRect.fromLTRBR(32, 30, 153, 80, const Radius.circular(24)),
          fill(const Color(0xFFF8FDFF)));
      textColor = const Color(0xFF2563EB);
    case 'bubble_neon':
      final neon = RRect.fromLTRBR(11, 12, 169, 86, const Radius.circular(22));
      canvas.drawRRect(neon, Paint()
        ..color = const Color(0xFF22D3EE).withValues(alpha: 0.7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      canvas.drawRRect(neon, fill(const Color(0xFF111827)));
      canvas.drawRRect(neon, stroke(const Color(0xFF22D3EE), 5));
      canvas.drawPath(Path()..moveTo(48, 84)..lineTo(35, 101)..lineTo(74, 85)..close(),
          fill(const Color(0xFF111827)));
      canvas.drawLine(const Offset(36, 100), const Offset(48, 84), stroke(const Color(0xFF22D3EE), 4));
      textColor = const Color(0xFFF0ABFC);
    case 'bubble_funny':
      final funny = Path()
        ..moveTo(26, 20)..quadraticBezierTo(70, 5, 125, 18)
        ..quadraticBezierTo(170, 8, 168, 45)
        ..quadraticBezierTo(177, 77, 142, 84)
        ..lineTo(62, 86)..lineTo(39, 101)..lineTo(43, 82)
        ..quadraticBezierTo(9, 78, 13, 48)
        ..quadraticBezierTo(9, 26, 26, 20)..close();
      canvas.drawPath(funny.shift(const Offset(3, 4)), fill(const Color(0x660F172A)));
      canvas.drawPath(funny, fill(const Color(0xFFF9A8D4)));
      canvas.drawPath(funny, stroke(const Color(0xFF7C3AED), 5));
      canvas.drawCircle(const Offset(147, 30), 5, fill(const Color(0xFFFDE047)));
      textColor = const Color(0xFF581C87);
    case 'bubble_victory':
      final banner = Path()
        ..moveTo(22, 18)..lineTo(158, 18)..lineTo(170, 31)
        ..lineTo(160, 82)..lineTo(95, 82)..lineTo(69, 102)
        ..lineTo(70, 82)..lineTo(20, 82)..lineTo(10, 67)
        ..lineTo(10, 32)..close();
      canvas.drawPath(banner.shift(const Offset(3, 4)), fill(const Color(0x660F172A)));
      canvas.drawPath(banner, fill(const Color(0xFFFFF7CC)));
      canvas.drawPath(banner, stroke(const Color(0xFFD97706), 5));
      canvas.drawLine(const Offset(24, 28), const Offset(156, 28), stroke(const Color(0xFFFBBF24), 4));
      canvas.drawLine(const Offset(24, 72), const Offset(155, 72), stroke(const Color(0xFFFBBF24), 4));
      textColor = const Color(0xFF92400E);
    default:
      canvas.restore();
      return;
  }

  final fontSize = word.length > 8 ? 18.0 : word.length > 5 ? 23.0 : 31.0;
  final painter = TextPainter(
    text: TextSpan(
      text: word,
      style: TextStyle(
        color: textColor,
        fontSize: fontSize,
        fontWeight: FontWeight.w900,
        fontFamily: id == 'bubble_pixel' ? 'monospace' : null,
        letterSpacing: id == 'bubble_pixel' ? 1 : 0,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout(maxWidth: 145);
  painter.paint(canvas, Offset(90 - painter.width / 2, 52 - painter.height / 2));
  canvas.restore();
}
