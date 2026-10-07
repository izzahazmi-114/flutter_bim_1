import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

/// Bimo's facial expression. The design source is design/mascot/bimo.svg.
enum MascotMood {
  idle,
  happy,
  sad,
  sleepy,

  /// Wide eyes and an "O" mouth, with a "!": a new badge, a big moment.
  surprised,

  /// Looking up, one brow raised, thought bubbles: working something out.
  thinking,

  /// One eye closed, tongue out: a tip, something fun.
  wink,

  /// Heart eyes and floating hearts: a goal reached, a favourite.
  love,

  /// Raised brows, a big toothy smile and cheer lines: well done.
  proud,

  /// Worried brows, a wobbly smile and a sweat drop: a gentle "try again"
  /// for mistakes, kinder than [sad].
  oops,
}

/// Plays one-shot animations on a [Mascot], e.g. `controller.celebrate()`.
class MascotController {
  _MascotState? _state;

  /// Jumps twice, waves and sparkles.
  void celebrate() => _state?._play(_state!._celebrate);

  /// Waves the thumb.
  void wave() => _state?._play(_state!._wave);

  /// Blinks once (Bimo also blinks by itself every few seconds).
  void blink() => _state?._blinkOnce();
}

/// Bimo, the app mascot: a friendly hand drawn in code, so it is sharp at any
/// size, has a transparent background and works in dark mode.
///
/// It bobs and blinks on its own. Set [mood] for the expression, use a
/// [MascotController] for one-shot animations, and tap it to make it wave.
class Mascot extends StatefulWidget {
  const Mascot({
    super.key,
    this.mood = MascotMood.idle,
    this.size = 120,
    this.controller,
    this.celebrateOnStart = false,
  });

  final MascotMood mood;

  /// Height in logical pixels (width is 5/6 of it).
  final double size;
  final MascotController? controller;
  final bool celebrateOnStart;

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with TickerProviderStateMixin {
  late final _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  // Lids close quickly and open a little slower, like a real blink.
  late final _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
    reverseDuration: const Duration(milliseconds: 140),
  );
  late final _celebrate = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  Timer? _blinkTimer;
  final _random = Random();

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _scheduleBlink();
    if (widget.celebrateOnStart) _celebrate.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the system "reduce motion" setting: no idle bobbing.
    if (MediaQuery.disableAnimationsOf(context)) {
      _bob.stop();
    } else if (!_bob.isAnimating) {
      _bob.repeat();
    }
  }

  @override
  void didUpdateWidget(Mascot old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._state = null;
      widget.controller?._state = this;
    }
  }

  /// Blinks every 2-5 s; sometimes a quick double blink.
  void _scheduleBlink() {
    _blinkTimer = Timer(Duration(milliseconds: 2000 + _random.nextInt(3000)), () async {
      await _blinkOnce();
      if (mounted && _random.nextDouble() < 0.25) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        await _blinkOnce();
      }
      if (mounted) _scheduleBlink();
    });
  }

  Future<void> _blinkOnce() async {
    if (!mounted || _blink.isAnimating) return;
    await _blink.forward(from: 0);
    if (mounted) await _blink.reverse();
  }

  void _play(AnimationController c) => c.forward(from: 0);

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller!._state = null;
    _blinkTimer?.cancel();
    _bob.dispose();
    _blink.dispose();
    _celebrate.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: () => _play(_wave),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.size * 400 / 480, widget.size),
          painter: _BimoPainter(
            mood: widget.mood,
            dark: dark,
            bob: _bob,
            blink: _blink,
            celebrate: _celebrate,
            wave: _wave,
          ),
        ),
      ),
    );
  }
}

/// Draws Bimo in the 400 x 480 space of bimo.svg, scaled to fit.
class _BimoPainter extends CustomPainter {
  _BimoPainter({
    required this.mood,
    required this.dark,
    required this.bob,
    required this.blink,
    required this.celebrate,
    required this.wave,
  }) : super(repaint: Listenable.merge([bob, blink, celebrate, wave]));

  final MascotMood mood;
  final bool dark;
  final Animation<double> bob, blink, celebrate, wave;

  static const _teal = Color(0xFF14B8A6);
  static const _tealDark = Color(0xFF0F766E);
  static const _nail = Color(0xFFCCFBF1);
  static const _navy = Color(0xFF0F172A);
  static const _blue = Color(0xFF2563EB);
  static const _cheek = Color(0xFFFDA4AF);

  Paint _fill(Color c) => Paint()..color = c;

  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / 400, size.height / 480);
    canvas.scale(scale);

    final celebrating = celebrate.value > 0 && celebrate.value < 1;
    final c = celebrate.value;
    // Two hops, the second a bit lower.
    final jump = celebrating ? (sin(c * 2 * pi).abs() * 40 * (1 - c * 0.35)) : 0.0;
    final sleepy = mood == MascotMood.sleepy;
    final bobY = sin(bob.value * 2 * pi) * (sleepy ? 6 : 4);

    // Shadow stays on the ground and shrinks while jumping.
    final shadowScale = 1 - jump / 120;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(200, 452), width: 184 * shadowScale, height: 24 * shadowScale),
      _fill((dark ? Colors.white : _navy).withValues(alpha: dark ? 0.08 : 0.12)),
    );

    canvas.save();
    canvas.translate(0, bobY - jump);
    _legs(canvas);
    _fingers(canvas);
    _thumb(canvas, celebrating ? c : null);
    _palm(canvas);
    _face(canvas, celebrating: celebrating);
    if ((mood == MascotMood.sad || mood == MascotMood.oops) && !celebrating) _sweat(canvas);
    canvas.restore();

    if (celebrating) {
      _sparkles(canvas, c);
      return;
    }
    switch (mood) {
      case MascotMood.sleepy:
        _zzz(canvas);
      case MascotMood.surprised:
        _exclaim(canvas);
      case MascotMood.thinking:
        _thinkDots(canvas);
      case MascotMood.love:
        _hearts(canvas);
      case MascotMood.proud:
        _cheer(canvas);
      case MascotMood.idle || MascotMood.happy || MascotMood.sad || MascotMood.wink || MascotMood.oops:
        break;
    }
  }

  void _legs(Canvas canvas) {
    final leg = _fill(dark ? const Color(0xFF64748B) : _navy);
    for (final (x, shoeX, shineX) in [(160.0, 164.0, 156.0), (218.0, 236.0, 244.0)]) {
      canvas.drawRRect(RRect.fromLTRBR(x, 360, x + 22, 430, const Radius.circular(11)), leg);
      canvas.drawOval(Rect.fromCenter(center: Offset(shoeX, 434), width: 52, height: 28), _fill(_blue));
      canvas.drawOval(
        Rect.fromCenter(center: Offset(shineX, 429), width: 18, height: 8),
        _fill(Colors.white.withValues(alpha: 0.5)),
      );
    }
  }

  void _finger(Canvas canvas, Rect r, double nailW) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width / 2));
    canvas.drawRRect(rr, _fill(_teal));
    canvas.drawRRect(rr, _stroke(_tealDark, 6));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(r.center.dx, r.top + 20), width: nailW, height: nailW * 0.8),
      _fill(_nail),
    );
  }

  void _fingers(Canvas canvas) {
    _finger(canvas, const Rect.fromLTWH(114, 96, 42, 150), 22);
    _finger(canvas, const Rect.fromLTWH(158, 70, 42, 170), 22);
    _finger(canvas, const Rect.fromLTWH(202, 80, 42, 160), 22);
    _finger(canvas, const Rect.fromLTWH(246, 112, 38, 130), 20);
  }

  /// [celebrateT] is the celebrate progress, or null when not celebrating.
  void _thumb(Canvas canvas, double? celebrateT) {
    var angle = -38 * pi / 180;
    if (wave.value > 0 && wave.value < 1) angle += sin(wave.value * 4 * pi) * 0.45 * (1 - wave.value);
    if (celebrateT != null) angle += sin(celebrateT * 6 * pi) * 0.4;
    canvas.save();
    canvas.translate(122, 300);
    canvas.rotate(angle);
    canvas.translate(-122, -300);
    _finger(canvas, const Rect.fromLTWH(100, 196, 44, 120), 22);
    canvas.restore();
  }

  void _palm(Canvas canvas) {
    final palm = RRect.fromLTRBR(106, 196, 296, 376, const Radius.circular(72));
    canvas.drawRRect(palm, _fill(_teal));
    canvas.drawRRect(palm, _stroke(_tealDark, 6));
    canvas.save();
    canvas.translate(146, 232);
    canvas.rotate(-25 * pi / 180);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 40, height: 22),
      _fill(Colors.white.withValues(alpha: 0.3)),
    );
    canvas.restore();
  }

  void _arc(Canvas canvas, double x1, double y, double cx, double cy, double x2, double w) {
    canvas.drawPath(
      Path()
        ..moveTo(x1, y)
        ..quadraticBezierTo(cx, cy, x2, y),
      _stroke(_navy, w),
    );
  }

  void _face(Canvas canvas, {required bool celebrating}) {
    final m = celebrating ? MascotMood.happy : mood;
    // Cheeks
    for (final x in [146.0, 256.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, 312), width: 32, height: 20),
        _fill(_cheek.withValues(alpha: 0.9)),
      );
    }

    // Eyes: squinty arcs while celebrating, closed when sleepy, otherwise
    // open and blinking (shapes per mood).
    final open = 1 - blink.value;
    if (celebrating) {
      _arc(canvas, 152, 282, 168, 262, 184, 6);
      _arc(canvas, 218, 282, 234, 262, 250, 6);
    } else if (m == MascotMood.love) {
      for (final cx in [168.0, 234.0]) {
        _heart(canvas, Offset(cx, 278), 1, const Color(0xFFF43F5E), const Color(0xFFBE123C));
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx - 8, 270), width: 8, height: 6),
          _fill(Colors.white.withValues(alpha: 0.8)),
        );
      }
    } else if (m == MascotMood.sleepy || (open < 0.2 && m != MascotMood.wink)) {
      _arc(canvas, 152, 276, 168, 290, 184, 6);
      _arc(canvas, 218, 276, 234, 290, 250, 6);
    } else {
      if (m == MascotMood.wink) {
        _arc(canvas, 152, 282, 168, 262, 184, 6);
      }
      for (final cx in [168.0, 234.0]) {
        if (m == MascotMood.wink && cx == 168) continue;
        _eye(canvas, cx, open < 0.2 ? 0.2 : open, m);
      }
    }

    // Brows
    final brow = _stroke(_navy, 5);
    switch (m) {
      case MascotMood.sad || MascotMood.oops:
        canvas.drawLine(const Offset(152, 246), const Offset(182, 240), brow);
        canvas.drawLine(const Offset(220, 240), const Offset(250, 246), brow);
      case MascotMood.surprised || MascotMood.proud:
        _arc2(canvas, 150, 240, 168, 228, 186, 238, 5);
        _arc2(canvas, 216, 238, 234, 228, 252, 240, 5);
      case MascotMood.thinking:
        canvas.drawLine(const Offset(152, 248), const Offset(182, 247), brow);
        _arc2(canvas, 218, 240, 234, 228, 250, 236, 5);
      case MascotMood.idle || MascotMood.happy || MascotMood.sleepy || MascotMood.wink || MascotMood.love:
        break;
    }

    // Mouth
    switch (m) {
      case MascotMood.happy || MascotMood.love:
        final mouth = Path()
          ..moveTo(180, 310)
          ..quadraticBezierTo(201, 350, 222, 310)
          ..close();
        canvas.drawPath(mouth, _fill(_navy));
        canvas.drawPath(mouth, _stroke(_navy, 4));
        canvas.drawOval(Rect.fromCenter(center: const Offset(201, 328), width: 18, height: 12), _fill(const Color(0xFFFB7185)));
      case MascotMood.sad:
        _arc(canvas, 186, 326, 201, 312, 216, 5);
      case MascotMood.sleepy:
        // Small "o" that breathes with the bob.
        final breathe = 1 + sin(bob.value * 2 * pi) * 0.15;
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(201, 320), width: 16 * breathe, height: 20 * breathe),
          _fill(_navy),
        );
      case MascotMood.surprised:
        canvas.drawOval(Rect.fromCenter(center: const Offset(201, 324), width: 22, height: 28), _fill(_navy));
      case MascotMood.thinking:
        canvas.drawLine(const Offset(187, 323), const Offset(215, 316), _stroke(_navy, 5));
      case MascotMood.wink:
        canvas.drawCircle(const Offset(210, 328), 7, _fill(const Color(0xFFFB7185)));
        canvas.drawCircle(const Offset(210, 328), 7, _stroke(_navy, 3));
        _arc(canvas, 180, 312, 201, 336, 222, 5);
      case MascotMood.proud:
        final mouth = Path()
          ..moveTo(176, 310)
          ..quadraticBezierTo(201, 350, 226, 310)
          ..close();
        canvas.drawPath(mouth, _fill(_navy));
        canvas.drawPath(mouth, _stroke(_navy, 4));
        canvas.drawPath(
          Path()
            ..moveTo(181, 313)
            ..lineTo(221, 313)
            ..lineTo(217, 321)
            ..lineTo(185, 321)
            ..close(),
          _fill(Colors.white),
        );
      case MascotMood.oops:
        canvas.drawPath(
          Path()
            ..moveTo(184, 322)
            ..quadraticBezierTo(192, 313, 201, 319)
            ..quadraticBezierTo(210, 325, 218, 316),
          _stroke(_navy, 5),
        );
      case MascotMood.idle:
        _arc(canvas, 184, 314, 201, 332, 218, 5);
    }
  }

  /// An open eye at [cx], squashed by [open] while blinking. Surprised eyes
  /// are bigger with small pupils; thinking eyes look up and to the side.
  void _eye(Canvas canvas, double cx, double open, MascotMood m) {
    final surprised = m == MascotMood.surprised;
    canvas.save();
    canvas.translate(cx, surprised ? 274 : 276);
    canvas.scale(1, open);
    final white = Rect.fromCenter(center: Offset.zero, width: surprised ? 38 : 34, height: surprised ? 48 : 42);
    canvas.drawOval(white, _fill(Colors.white));
    canvas.drawOval(white, _stroke(_navy, 4));
    if (surprised) {
      canvas.drawCircle(const Offset(0, 3), 7, _fill(_navy));
      canvas.drawCircle(const Offset(3, -1), 2.5, _fill(Colors.white));
    } else if (m == MascotMood.thinking) {
      canvas.drawCircle(const Offset(9, -8), 10, _fill(_navy));
      canvas.drawCircle(const Offset(13, -13), 3.5, _fill(Colors.white));
    } else {
      canvas.drawCircle(const Offset(3, 3), 10, _fill(_navy));
      canvas.drawCircle(const Offset(7, -2), 3.5, _fill(Colors.white));
    }
    canvas.restore();
  }

  /// A curved line through (x1, y1) and (x2, y2), bending towards (cx, cy).
  void _arc2(Canvas canvas, double x1, double y1, double cx, double cy, double x2, double y2, double w) {
    canvas.drawPath(
      Path()
        ..moveTo(x1, y1)
        ..quadraticBezierTo(cx, cy, x2, y2),
      _stroke(_navy, w),
    );
  }

  /// A heart centred on [c], [k] times the size of the eye hearts.
  void _heart(Canvas canvas, Offset c, double k, Color fill, Color outline) {
    final path = Path()
      ..moveTo(c.dx, c.dy + 14 * k)
      ..cubicTo(c.dx - 24 * k, c.dy + k, c.dx - 15 * k, c.dy - 19 * k, c.dx, c.dy - 7 * k)
      ..cubicTo(c.dx + 15 * k, c.dy - 19 * k, c.dx + 24 * k, c.dy + k, c.dx, c.dy + 14 * k)
      ..close();
    canvas.drawPath(path, _fill(fill));
    canvas.drawPath(path, _stroke(outline, 3));
  }

  void _sweat(Canvas canvas) {
    final drop = Path()
      ..moveTo(276, 222)
      ..quadraticBezierTo(264, 246, 276, 254)
      ..quadraticBezierTo(288, 246, 276, 222)
      ..close();
    canvas.drawPath(drop, _fill(const Color(0xFF7DD3FC)));
    canvas.drawPath(drop, _stroke(const Color(0xFF0EA5E9), 3));
  }

  void _star(Canvas canvas, Offset c, double r, Color color) {
    final i = r * 0.3;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + i, c.dy - i)
        ..lineTo(c.dx + r, c.dy)
        ..lineTo(c.dx + i, c.dy + i)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - i, c.dy + i)
        ..lineTo(c.dx - r, c.dy)
        ..lineTo(c.dx - i, c.dy - i)
        ..close(),
      _fill(color),
    );
  }

  void _sparkles(Canvas canvas, double t) {
    // Pop in, twinkle, fade out.
    final opacity = t < 0.15 ? t / 0.15 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
    final twinkle = 0.8 + sin(t * 8 * pi) * 0.2;
    const yellow = Color(0xFFFACC15);
    const violet = Color(0xFF8B5CF6);
    for (final (pos, r, color) in [
      (const Offset(70, 142), 22.0, yellow),
      (const Offset(330, 107), 17.0, yellow),
      (const Offset(336, 223), 13.0, violet),
      (const Offset(54, 260), 10.0, violet),
    ]) {
      _star(canvas, pos, r * twinkle, color.withValues(alpha: opacity.clamp(0, 1).toDouble()));
    }
  }

  /// A purple "!" that bounces a little.
  void _exclaim(Canvas canvas) {
    final up = sin(bob.value * 4 * pi).abs() * 8;
    const purple = Color(0xFF8B5CF6);
    canvas.drawRRect(RRect.fromLTRBR(318, 80 - up, 332, 124 - up, const Radius.circular(7)), _fill(purple));
    canvas.drawCircle(Offset(325, 140 - up), 8, _fill(purple));
  }

  /// Three thought bubbles that light up one after another.
  void _thinkDots(Canvas canvas) {
    final base = dark ? Colors.white : _navy;
    for (final (i, (x, y, r)) in [(306.0, 150.0, 7.0), (324.0, 122.0, 10.0), (346.0, 88.0, 14.0)].indexed) {
      final t = (bob.value * 1.5 - i / 3) % 1;
      canvas.drawCircle(Offset(x, y), r, _fill(base.withValues(alpha: 0.18 + 0.25 * sin(t * pi))));
    }
  }

  /// Hearts that float up and down around Bimo.
  void _hearts(Canvas canvas) {
    for (final (i, (x, y, k, fill, outline)) in [
      (84.0, 150.0, 1.1, const Color(0xFFF43F5E), const Color(0xFFBE123C)),
      (328.0, 112.0, 0.8, const Color(0xFFF43F5E), const Color(0xFFBE123C)),
      (338.0, 222.0, 0.6, const Color(0xFFFB7185), const Color(0xFFE11D48)),
    ].indexed) {
      final dy = sin(bob.value * 2 * pi + i * 2) * 6;
      _heart(canvas, Offset(x, y + dy), k, fill, outline);
    }
  }

  /// Yellow "ta-da" lines either side of Bimo, pulsing.
  void _cheer(Canvas canvas) {
    final paint = _stroke(const Color(0xFFFACC15).withValues(alpha: 0.6 + 0.4 * sin(bob.value * 4 * pi).abs()), 7);
    for (final (a, b) in [
      (const Offset(78, 120), const Offset(60, 102)),
      (const Offset(70, 168), const Offset(46, 164)),
      (const Offset(322, 120), const Offset(340, 102)),
      (const Offset(330, 168), const Offset(354, 164)),
    ]) {
      canvas.drawLine(a, b, paint);
    }
  }

  void _zzz(Canvas canvas) {
    // Each z floats up and fades, one after another.
    for (var i = 0; i < 3; i++) {
      final t = (bob.value + i / 3) % 1;
      final tp = TextPainter(
        text: TextSpan(
          text: 'z',
          style: TextStyle(
            color: _blue.withValues(alpha: sin(t * pi)),
            fontSize: 22 + i * 6,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(296 + t * 50, 120 - t * 90));
    }
  }

  @override
  bool shouldRepaint(_BimoPainter old) => old.mood != mood || old.dark != dark;
}
