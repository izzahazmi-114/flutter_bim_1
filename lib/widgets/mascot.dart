import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/shop_item.dart';

/// Who is drawn. Design sources are in design/mascot/.
enum MascotCharacter {
  /// The app mascot: a friendly right hand (bimo.svg).
  bimo,

  /// Bimo's twin, the left hand: sporty and cheeky, the rival in Friend Duel (bima.svg).
  bima,

  /// Sang Kancil, the clever mousedeer: host of the puzzle games (kancil.svg).
  kancil,
}

/// A mascot's facial expression; every character has all of them.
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

  /// A flame of determination: a challenge, a long streak (Bima's special).
  firedUp,

  /// A sly look and a light bulb: a hint (Kancil's special).
  idea,
}

/// Plays one-shot animations on a [Mascot], e.g. `controller.celebrate()`.
class MascotController {
  _MascotState? _state;

  /// Jumps twice, waves and sparkles.
  void celebrate() => _state?._play(_state!._celebrate);

  /// Waves the thumb (Kancil wiggles his ears).
  void wave() => _state?._play(_state!._wave);

  /// Blinks once (Bimo also blinks by itself every few seconds).
  void blink() => _state?._blinkOnce();
}

/// A mascot ([character]: Bimo by default, Bima or Sang Kancil) drawn in
/// code, so it is sharp at any size, has a transparent background and works
/// in dark mode.
///
/// It bobs and blinks on its own. Set [mood] for the expression, use a
/// [MascotController] for one-shot animations, and tap it to make it wave.
class Mascot extends StatefulWidget {
  const Mascot({
    super.key,
    this.character = MascotCharacter.bimo,
    this.mood = MascotMood.idle,
    this.size = 120,
    this.controller,
    this.celebrateOnStart = false,
    this.outfit,
  });

  final MascotCharacter character;

  /// Bimo's outfit from the shop: null = what the player wears, '' = none.
  final String? outfit;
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
    // Only Bimo dresses up (the player's mascot).
    return ValueListenableBuilder<String?>(
      valueListenable: wornOutfit,
      builder: (context, worn, _) => GestureDetector(
        onTap: () => _play(_wave),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(widget.size * 400 / 480, widget.size),
            painter: _MascotPainter(
              character: widget.character,
              mood: widget.mood,
              dark: dark,
              bob: _bob,
              blink: _blink,
              celebrate: _celebrate,
              wave: _wave,
              outfit: widget.character == MascotCharacter.bimo ? (widget.outfit ?? worn) : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Colours for one character.
@immutable
class _Look {
  const _Look({
    required this.fill,
    required this.dark,
    required this.nail,
    required this.shoe,
    required this.cheek,
    required this.brow,
  });

  final Color fill;
  final Color dark;
  final Color nail;
  final Color shoe;
  final Color cheek;
  final Color brow;

  static const bimo = _Look(
    fill: Color(0xFF14B8A6),
    dark: Color(0xFF0F766E),
    nail: Color(0xFFCCFBF1),
    shoe: Color(0xFF2563EB),
    cheek: Color(0xE6FDA4AF),
    brow: Color(0xFF0F172A),
  );
  static const bima = _Look(
    fill: Color(0xFFFB923C),
    dark: Color(0xFFC2410C),
    nail: Color(0xFFFFEDD5),
    shoe: Color(0xFF8B5CF6),
    cheek: Color(0x59E11D48),
    brow: Color(0xFF0F172A),
  );
  static const kancil = _Look(
    fill: Color(0xFFB66A33),
    dark: Color(0xFF5C3317),
    nail: Color(0xFFFDE7C8), // muzzle and belly
    shoe: Color(0xFF0F172A), // hooves
    cheek: Color(0xE6FDA4AF),
    brow: Color(0xFF3F2A1D),
  );
}

/// Draws a mascot in the 400 x 480 space of its design file, scaled to fit.
/// The face is Bimo's (in bimo.svg coordinates), moved into place for Bima
/// and Sang Kancil, so every character has every expression.
class _MascotPainter extends CustomPainter {
  _MascotPainter({
    required this.character,
    required this.mood,
    required this.dark,
    required this.bob,
    required this.blink,
    required this.celebrate,
    required this.wave,
    this.outfit,
  }) : super(repaint: Listenable.merge([bob, blink, celebrate, wave]));

  final MascotCharacter character;

  /// Shop outfit id (Bimo only), or null/'' for none.
  final String? outfit;
  final MascotMood mood;
  final bool dark;
  final Animation<double> bob, blink, celebrate, wave;

  static const _navy = Color(0xFF0F172A);
  static const _blue = Color(0xFF2563EB);
  static const _purple = Color(0xFF8B5CF6);

  _Look get _look => switch (character) {
    MascotCharacter.bimo => _Look.bimo,
    MascotCharacter.bima => _Look.bima,
    MascotCharacter.kancil => _Look.kancil,
  };

  Paint _fill(Color c) => Paint()..color = c;

  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  bool get _waving => wave.value > 0 && wave.value < 1;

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
    if (character == MascotCharacter.kancil) {
      _kancil(canvas, celebrating ? c : null);
    } else {
      _legs(canvas);
      _hand(canvas, celebrating ? c : null);
    }
    // The face, in Bimo's coordinates, moved onto this character.
    canvas.save();
    switch (character) {
      case MascotCharacter.bimo:
        break;
      case MascotCharacter.bima:
        canvas.translate(-2, -2);
      case MascotCharacter.kancil:
        canvas.translate(200, 214);
        canvas.scale(1.15);
        canvas.translate(-201, -276);
    }
    _face(canvas, celebrating: celebrating);
    if ((mood == MascotMood.sad || mood == MascotMood.oops) && !celebrating) _sweat(canvas);
    canvas.restore();
    _outfit(canvas);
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
      case MascotMood.firedUp:
        _flame(canvas);
      case MascotMood.idea:
        _bulb(canvas);
      case MascotMood.idle || MascotMood.happy || MascotMood.sad || MascotMood.wink || MascotMood.oops:
        break;
    }
  }

  // ---- Shop outfits (Bimo, in bimo.svg coordinates) -----------------------------

  void _outfit(Canvas canvas) {
    switch (outfit) {
      case 'sunglasses':
        _sunglasses(canvas);
      case 'bowtie':
        _bowTie(canvas);
      case 'partyhat':
        _partyHat(canvas);
      case 'headphones':
        _headphones(canvas);
      case 'bungaraya':
        _hibiscus(canvas, const Offset(272, 214), 1);
      case 'crown':
        _crown(canvas);
    }
  }

  void _sunglasses(Canvas canvas) {
    final frame = _stroke(_navy, 6);
    canvas.drawLine(const Offset(144, 268), const Offset(110, 258), frame);
    canvas.drawLine(const Offset(258, 268), const Offset(292, 258), frame);
    canvas.drawLine(const Offset(192, 270), const Offset(210, 270), frame);
    for (final cx in [168.0, 234.0]) {
      final lens = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, 279), width: 52, height: 38), const Radius.circular(14));
      canvas.drawRRect(
        lens,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF334155), Color(0xFF0F172A)],
          ).createShader(lens.outerRect),
      );
      canvas.drawRRect(lens, frame);
      // Shine.
      canvas.drawLine(Offset(cx - 14, 270), Offset(cx - 4, 266), _stroke(Colors.white.withValues(alpha: 0.6), 4));
    }
  }

  void _bowTie(Canvas canvas) {
    const red = Color(0xFFE11D48);
    const dark = Color(0xFF9F1239);
    const c = Offset(201, 370);
    for (final dir in [-1.0, 1.0]) {
      final wing = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + dir * 38, c.dy - 20)
        ..quadraticBezierTo(c.dx + dir * 46, c.dy, c.dx + dir * 38, c.dy + 20)
        ..close();
      canvas.drawPath(wing, _fill(red));
      canvas.drawPath(wing, _stroke(dark, 4));
      // Polka dots.
      canvas.drawCircle(Offset(c.dx + dir * 26, c.dy - 4), 3.5, _fill(Colors.white.withValues(alpha: 0.8)));
      canvas.drawCircle(Offset(c.dx + dir * 32, c.dy + 9), 3, _fill(Colors.white.withValues(alpha: 0.8)));
    }
    final knot = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 20, height: 24), const Radius.circular(7));
    canvas.drawRRect(knot, _fill(red));
    canvas.drawRRect(knot, _stroke(dark, 4));
  }

  void _partyHat(Canvas canvas) {
    canvas.save();
    // On the middle finger, tipped a little.
    canvas.translate(179, 76);
    canvas.rotate(-10 * pi / 180);
    final cone = Path()
      ..moveTo(-30, 4)
      ..lineTo(30, 4)
      ..lineTo(0, -54)
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFEC4899), Color(0xFF8B5CF6)],
        ).createShader(const Rect.fromLTWH(-30, -54, 60, 58)),
    );
    canvas.save();
    canvas.clipPath(cone);
    for (final y in [-34.0, -12.0]) {
      canvas.drawLine(Offset(-30, y + 12), Offset(30, y - 8), _stroke(const Color(0xFFFACC15), 7));
    }
    canvas.restore();
    canvas.drawPath(cone, _stroke(const Color(0xFF6D28D9), 4));
    canvas.drawCircle(const Offset(0, -56), 10, _fill(const Color(0xFFFACC15)));
    canvas.drawCircle(const Offset(0, -56), 10, _stroke(const Color(0xFFCA8A04), 3));
    canvas.restore();
  }

  void _headphones(Canvas canvas) {
    const band = Color(0xFF334155);
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(201, 262), width: 214, height: 420),
      pi,
      pi,
      false,
      _stroke(band, 14),
    );
    for (final x in [94.0, 308.0]) {
      final cup = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 272), width: 34, height: 68), const Radius.circular(16));
      canvas.drawRRect(cup, _fill(_blue));
      canvas.drawRRect(cup, _stroke(band, 5));
      canvas.drawLine(Offset(x, 252), Offset(x, 292), _stroke(Colors.white.withValues(alpha: 0.45), 5));
    }
  }

  /// A red bunga raya (hibiscus), as worn by Bimo and on the avatar frame.
  void _hibiscus(Canvas canvas, Offset c, double scale) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(scale);
    for (var i = 0; i < 5; i++) {
      canvas.save();
      canvas.rotate(i * 2 * pi / 5);
      final petal = Rect.fromCenter(center: const Offset(0, -17), width: 26, height: 30);
      canvas.drawOval(petal, _fill(const Color(0xFFEF4444)));
      canvas.drawOval(petal, _stroke(const Color(0xFFB91C1C), 3));
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, 6, _fill(const Color(0xFF9F1239)));
    // The long stamen with pollen.
    canvas.drawLine(Offset.zero, const Offset(-14, -26), _stroke(const Color(0xFFFDE68A), 4));
    for (final p in [const Offset(-14, -28), const Offset(-19, -24), const Offset(-10, -31)]) {
      canvas.drawCircle(p, 3, _fill(const Color(0xFFFACC15)));
    }
    canvas.restore();
  }

  void _crown(Canvas canvas) {
    canvas.save();
    canvas.translate(180, 46);
    canvas.rotate(-6 * pi / 180);
    final crown = Path()
      ..moveTo(-38, 22)
      ..lineTo(-38, -12)
      ..lineTo(-19, 4)
      ..lineTo(0, -26)
      ..lineTo(19, 4)
      ..lineTo(38, -12)
      ..lineTo(38, 22)
      ..close();
    canvas.drawPath(
      crown,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFDE047), Color(0xFFF59E0B)],
        ).createShader(const Rect.fromLTWH(-38, -26, 76, 48)),
    );
    canvas.drawPath(crown, _stroke(const Color(0xFFB45309), 4));
    canvas.drawCircle(const Offset(0, 10), 6, _fill(const Color(0xFFE11D48)));
    canvas.drawCircle(const Offset(-22, 12), 4.5, _fill(_blue));
    canvas.drawCircle(const Offset(22, 12), 4.5, _fill(const Color(0xFF22C55E)));
    for (final p in [const Offset(-38, -14), const Offset(0, -28), const Offset(38, -14)]) {
      canvas.drawCircle(p, 5, _fill(const Color(0xFFFEF3C7)));
    }
    canvas.restore();
  }

  // ---- Hands (Bimo, and Bima mirrored) -------------------------------------------

  void _legs(Canvas canvas) {
    final leg = _fill(dark ? const Color(0xFF64748B) : _navy);
    for (final (x, shoeX, shineX) in [(160.0, 164.0, 156.0), (218.0, 236.0, 244.0)]) {
      canvas.drawRRect(RRect.fromLTRBR(x, 360, x + 22, 430, const Radius.circular(11)), leg);
      canvas.drawOval(Rect.fromCenter(center: Offset(shoeX, 434), width: 52, height: 28), _fill(_look.shoe));
      canvas.drawOval(
        Rect.fromCenter(center: Offset(shineX, 429), width: 18, height: 8),
        _fill(Colors.white.withValues(alpha: 0.5)),
      );
    }
  }

  void _finger(Canvas canvas, Rect r, double nailW) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width / 2));
    canvas.drawRRect(rr, _fill(_look.fill));
    canvas.drawRRect(rr, _stroke(_look.dark, 6));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(r.center.dx, r.top + 20), width: nailW, height: nailW * 0.8),
      _fill(_look.nail),
    );
  }

  /// Fingers, thumb and palm. Bima is Bimo mirrored (a left hand) with a
  /// sweatband and a plaster on the index finger.
  void _hand(Canvas canvas, double? celebrateT) {
    final bima = character == MascotCharacter.bima;
    canvas.save();
    if (bima) {
      canvas.translate(398, 0);
      canvas.scale(-1, 1);
    }
    _finger(canvas, const Rect.fromLTWH(114, 96, 42, 150), 22);
    if (bima) _plaster(canvas);
    _finger(canvas, const Rect.fromLTWH(158, 70, 42, 170), 22);
    _finger(canvas, const Rect.fromLTWH(202, 80, 42, 160), 22);
    _finger(canvas, const Rect.fromLTWH(246, 112, 38, 130), 20);
    _thumb(canvas, celebrateT);
    final palm = RRect.fromLTRBR(106, 196, 296, 376, const Radius.circular(72));
    canvas.drawRRect(palm, _fill(_look.fill));
    if (bima) {
      canvas.save();
      canvas.clipRRect(palm);
      canvas.drawRect(const Rect.fromLTWH(100, 340, 200, 30), _fill(_purple));
      canvas.drawRect(const Rect.fromLTWH(100, 351, 200, 7), _fill(Colors.white.withValues(alpha: 0.85)));
      canvas.restore();
    }
    canvas.drawRRect(palm, _stroke(_look.dark, 6));
    canvas.save();
    canvas.translate(146, 232);
    canvas.rotate(-25 * pi / 180);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 40, height: 22),
      _fill(Colors.white.withValues(alpha: 0.3)),
    );
    canvas.restore();
    canvas.restore();
  }

  /// [celebrateT] is the celebrate progress, or null when not celebrating.
  void _thumb(Canvas canvas, double? celebrateT) {
    var angle = -38 * pi / 180;
    if (_waving) angle += sin(wave.value * 4 * pi) * 0.45 * (1 - wave.value);
    if (celebrateT != null) angle += sin(celebrateT * 6 * pi) * 0.4;
    canvas.save();
    canvas.translate(122, 300);
    canvas.rotate(angle);
    canvas.translate(-122, -300);
    _finger(canvas, const Rect.fromLTWH(100, 196, 44, 120), 22);
    canvas.restore();
  }

  /// Bima's plaster, across the index finger (in the hand's own coordinates).
  void _plaster(Canvas canvas) {
    canvas.save();
    canvas.translate(135, 168);
    canvas.rotate(-18 * pi / 180);
    canvas.translate(-135, -168);
    final band = RRect.fromLTRBR(111, 157, 159, 179, const Radius.circular(8));
    canvas.drawRRect(band, _fill(const Color(0xFFFDE68A)));
    canvas.drawRect(const Rect.fromLTWH(126, 157, 18, 22), _fill(const Color(0xFFFCD34D)));
    canvas.drawRRect(band, _stroke(const Color(0xFFD97706), 3));
    for (final (x, y) in [(131.0, 164.0), (139.0, 164.0), (131.0, 172.0), (139.0, 172.0)]) {
      canvas.drawCircle(Offset(x, y), 1.8, _fill(const Color(0xFFD97706)));
    }
    canvas.restore();
  }

  // ---- Sang Kancil -------------------------------------------------------------------

  void _kancil(Canvas canvas, double? celebrateT) {
    final look = _look;
    final body = _fill(look.fill);
    final outline = _stroke(look.dark, 6);
    const backLeg = Color(0xFF8A5428);
    final hoof = _fill(dark ? const Color(0xFF64748B) : _navy);

    // Back legs, a little behind and darker.
    for (final x in [146.0, 236.0]) {
      final leg = RRect.fromLTRBR(x, 360, x + 18, 434, const Radius.circular(9));
      canvas.drawRRect(leg, _fill(backLeg));
      canvas.drawRRect(leg, _stroke(look.dark, 5));
      canvas.drawOval(Rect.fromCenter(center: Offset(x + 9, 436), width: 26, height: 16), hoof);
    }
    // Tail: wags with the bob, fast when happy.
    final happy = celebrateT != null || mood == MascotMood.happy || mood == MascotMood.proud;
    canvas.save();
    canvas.translate(262, 352);
    canvas.rotate(sin(bob.value * 2 * pi * (happy ? 6 : 1)) * (happy ? 0.35 : 0.12));
    canvas.translate(-262, -352);
    final tail = Path()
      ..moveTo(258, 352)
      ..quadraticBezierTo(286, 326, 290, 340)
      ..quadraticBezierTo(292, 356, 266, 362)
      ..close();
    canvas.drawPath(tail, body);
    canvas.drawPath(tail, _stroke(look.dark, 5));
    canvas.drawPath(
      Path()
        ..moveTo(282, 336)
        ..quadraticBezierTo(290, 338, 289, 346),
      _stroke(Colors.white, 5),
    );
    canvas.restore();
    // Front legs, under the body.
    for (final x in [168.0, 212.0]) {
      final leg = RRect.fromLTRBR(x, 372, x + 20, 434, const Radius.circular(10));
      canvas.drawRRect(leg, body);
      canvas.drawRRect(leg, _stroke(look.dark, 5));
      canvas.drawOval(Rect.fromCenter(center: Offset(x + 10, 438), width: 30, height: 18), hoof);
    }
    // Body, belly and the white throat marking.
    final torso = Rect.fromCenter(center: const Offset(200, 346), width: 144, height: 104);
    canvas.drawOval(torso, body);
    canvas.drawOval(torso, outline);
    canvas.drawOval(Rect.fromCenter(center: const Offset(200, 374), width: 76, height: 40), _fill(look.nail));
    canvas.drawPath(
      Path()
        ..moveTo(170, 312)
        ..lineTo(200, 330)
        ..lineTo(230, 312),
      _stroke(Colors.white, 9),
    );

    // Ears: droop when sad or sleepy, wiggle when tapped or celebrating.
    final droop = switch (mood) {
      MascotMood.sad || MascotMood.oops || MascotMood.sleepy => 0.35,
      MascotMood.surprised || MascotMood.happy || MascotMood.proud => -0.08,
      _ => 0.0,
    };
    var wiggle = 0.0;
    if (_waving) wiggle = sin(wave.value * 6 * pi) * 0.25 * (1 - wave.value);
    if (celebrateT != null) wiggle = sin(celebrateT * 8 * pi) * 0.2;
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      final base = Offset(200 + side * 50, 168);
      canvas.translate(base.dx, base.dy);
      canvas.rotate(side * (droop + wiggle));
      canvas.translate(-base.dx, -base.dy);
      double x(double v) => 200 + side * v;
      final ear = Path()
        ..moveTo(x(50), 168)
        ..quadraticBezierTo(x(108), 120, x(122), 58)
        ..quadraticBezierTo(x(68), 82, x(24), 150)
        ..close();
      canvas.drawPath(ear, body);
      canvas.drawPath(ear, outline);
      canvas.drawPath(
        Path()
          ..moveTo(x(50), 156)
          ..quadraticBezierTo(x(92), 120, x(102), 82)
          ..quadraticBezierTo(x(66), 102, x(36), 146)
          ..close(),
        _fill(const Color(0xFFFDA4AF)),
      );
      canvas.restore();
    }

    // Head, shine, forehead stripe, muzzle and nose; the face goes on top.
    final head = Rect.fromCenter(center: const Offset(200, 222), width: 184, height: 160);
    canvas.drawOval(head, body);
    canvas.drawOval(head, outline);
    canvas.save();
    canvas.translate(148, 178);
    canvas.rotate(-25 * pi / 180);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 40, height: 22),
      _fill(Colors.white.withValues(alpha: 0.25)),
    );
    canvas.restore();
    canvas.drawPath(
      Path()
        ..moveTo(200, 146)
        ..quadraticBezierTo(190, 176, 200, 204)
        ..quadraticBezierTo(210, 176, 200, 146)
        ..close(),
      _fill(backLeg),
    );
    canvas.drawOval(Rect.fromCenter(center: const Offset(200, 260), width: 88, height: 64), _fill(look.nail));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(200, 246), width: 30, height: 20),
      _fill(const Color(0xFF3F2A1D)),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(195, 243), width: 10, height: 6),
      _fill(Colors.white.withValues(alpha: 0.5)),
    );
  }

  // ---- Face (Bimo's coordinates) --------------------------------------------------------

  void _arc(Canvas canvas, double x1, double y, double cx, double cy, double x2, double w) {
    canvas.drawPath(
      Path()
        ..moveTo(x1, y)
        ..quadraticBezierTo(cx, cy, x2, y),
      _stroke(_navy, w),
    );
  }

  /// A curved line through (x1, y1) and (x2, y2), bending towards (cx, cy).
  void _arc2(
    Canvas canvas,
    double x1,
    double y1,
    double cx,
    double cy,
    double x2,
    double y2,
    double w, [
    Color? color,
  ]) {
    canvas.drawPath(
      Path()
        ..moveTo(x1, y1)
        ..quadraticBezierTo(cx, cy, x2, y2),
      _stroke(color ?? _navy, w),
    );
  }

  void _face(Canvas canvas, {required bool celebrating}) {
    final m = celebrating ? MascotMood.happy : mood;
    final look = _look;
    final kancil = character == MascotCharacter.kancil;

    // Cheeks (Bima's have freckles).
    for (final x in [146.0, 256.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 312), width: 32, height: 20), _fill(look.cheek));
    }
    if (character == MascotCharacter.bima) {
      final freckle = _fill(const Color(0xB39A3412));
      for (final (x, y, r) in [
        (136.0, 300.0, 2.6),
        (146.0, 296.0, 2.2),
        (154.0, 302.0, 2.4),
        (248.0, 302.0, 2.4),
        (256.0, 296.0, 2.2),
        (266.0, 300.0, 2.6),
      ]) {
        canvas.drawCircle(Offset(x, y), r, freckle);
      }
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
      if (m == MascotMood.wink) _arc(canvas, 152, 282, 168, 262, 184, 6);
      for (final cx in [168.0, 234.0]) {
        if (m == MascotMood.wink && cx == 168) continue;
        _eye(canvas, cx, open < 0.2 ? 0.2 : open, m);
        if (m == MascotMood.idea) _slyLid(canvas, cx);
      }
      // Kancil's eyelash flicks.
      if (kancil && m != MascotMood.surprised) {
        if (m != MascotMood.wink) canvas.drawLine(const Offset(152, 262), const Offset(145, 255), _stroke(_navy, 4));
        canvas.drawLine(const Offset(250, 262), const Offset(257, 255), _stroke(_navy, 4));
      }
    }

    // Brows: the character's own in calm moods, otherwise the mood's.
    final brow = _stroke(look.brow, 5);
    switch (m) {
      case MascotMood.sad || MascotMood.oops:
        canvas.drawLine(const Offset(152, 246), const Offset(182, 240), brow);
        canvas.drawLine(const Offset(220, 240), const Offset(250, 246), brow);
      case MascotMood.surprised || MascotMood.proud:
        _arc2(canvas, 150, 240, 168, 228, 186, 238, 5, look.brow);
        _arc2(canvas, 216, 238, 234, 228, 252, 240, 5, look.brow);
      case MascotMood.thinking:
        canvas.drawLine(const Offset(152, 248), const Offset(182, 247), brow);
        _arc2(canvas, 218, 240, 234, 228, 250, 236, 5, look.brow);
      case MascotMood.idle || MascotMood.wink || MascotMood.firedUp || MascotMood.idea:
        switch (character) {
          case MascotCharacter.bimo:
            break;
          case MascotCharacter.bima: // one brow cocked
            _arc2(canvas, 152, 248, 168, 240, 184, 246, 5, look.brow);
            _arc2(canvas, 218, 238, 234, 228, 250, 234, 5, look.brow);
          case MascotCharacter.kancil: // clever, one slightly raised
            _arc2(canvas, 152, 250, 166, 245, 180, 250, 5, look.brow);
            _arc2(canvas, 222, 246, 236, 239, 250, 245, 5, look.brow);
        }
      case MascotMood.happy || MascotMood.sleepy || MascotMood.love:
        break;
    }

    // Mouth (Kancil's sits a little lower, below his nose).
    canvas.save();
    if (kancil) canvas.translate(0, 7);
    switch (m) {
      case MascotMood.happy || MascotMood.love:
        final mouth = Path()
          ..moveTo(180, 310)
          ..quadraticBezierTo(201, 350, 222, 310)
          ..close();
        canvas.drawPath(mouth, _fill(_navy));
        canvas.drawPath(mouth, _stroke(_navy, 4));
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(201, 328), width: 18, height: 12),
          _fill(const Color(0xFFFB7185)),
        );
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
      case MascotMood.idle || MascotMood.firedUp || MascotMood.idea:
        switch (character) {
          case MascotCharacter.bimo:
            _arc(canvas, 184, 314, 201, 332, 218, 5);
          case MascotCharacter.bima: // lopsided grin
            _arc2(canvas, 182, 312, 206, 336, 226, 306, 5);
          case MascotCharacter.kancil: // knowing half-smile
            _arc2(canvas, 189, 318, 203, 328, 218, 314, 5);
        }
    }
    canvas.restore();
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

  /// Half-closed lid over an open eye, for the sly "I know something" look.
  void _slyLid(Canvas canvas, double cx) {
    canvas.drawRect(Rect.fromLTRB(cx - 20, 252, cx + 20, 272), _fill(_look.fill));
    canvas.drawLine(Offset(cx - 18, 272), Offset(cx + 18, 270), _stroke(_navy, 5));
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

  // ---- Extras around the character --------------------------------------------------------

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
    for (final (pos, r, color) in [
      (const Offset(70, 142), 22.0, yellow),
      (const Offset(330, 107), 17.0, yellow),
      (const Offset(336, 223), 13.0, _purple),
      (const Offset(54, 260), 10.0, _purple),
    ]) {
      _star(canvas, pos, r * twinkle, color.withValues(alpha: opacity.clamp(0, 1).toDouble()));
    }
  }

  /// A purple "!" that bounces a little.
  void _exclaim(Canvas canvas) {
    final up = sin(bob.value * 4 * pi).abs() * 8;
    canvas.drawRRect(RRect.fromLTRBR(318, 80 - up, 332, 124 - up, const Radius.circular(7)), _fill(_purple));
    canvas.drawCircle(Offset(325, 140 - up), 8, _fill(_purple));
  }

  /// Three thought bubbles that light up one after another.
  void _thinkDots(Canvas canvas) {
    final base = dark ? Colors.white : _navy;
    for (final (i, (x, y, r)) in [(306.0, 150.0, 7.0), (324.0, 122.0, 10.0), (346.0, 88.0, 14.0)].indexed) {
      final t = (bob.value * 1.5 - i / 3) % 1;
      canvas.drawCircle(Offset(x, y), r, _fill(base.withValues(alpha: 0.18 + 0.25 * sin(t * pi))));
    }
  }

  /// Hearts that float up and down around the character.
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

  /// Yellow "ta-da" lines either side, pulsing.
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

  /// A flickering flame of determination (bima.svg's fired_up).
  void _flame(Canvas canvas) {
    final flicker = 1 + sin(bob.value * 10 * pi) * 0.06;
    canvas.save();
    canvas.translate(340, 210);
    canvas.scale(1 / flicker, flicker);
    canvas.translate(-340, -210);
    final outer = Path()
      ..moveTo(318, 196)
      ..quadraticBezierTo(300, 160, 322, 130)
      ..quadraticBezierTo(326, 156, 342, 164)
      ..quadraticBezierTo(346, 140, 338, 122)
      ..quadraticBezierTo(372, 150, 360, 196)
      ..quadraticBezierTo(344, 214, 318, 196)
      ..close();
    canvas.drawPath(outer, _fill(const Color(0xFFF97316)));
    canvas.drawPath(outer, _stroke(const Color(0xFFC2410C), 3));
    canvas.drawPath(
      Path()
        ..moveTo(326, 192)
        ..quadraticBezierTo(318, 172, 330, 158)
        ..quadraticBezierTo(334, 174, 346, 178)
        ..quadraticBezierTo(352, 192, 340, 200)
        ..close(),
      _fill(const Color(0xFFFACC15)),
    );
    canvas.restore();
  }

  /// A glowing light bulb for hints (kancil.svg's idea).
  void _bulb(Canvas canvas) {
    final glow = 0.5 + 0.5 * sin(bob.value * 4 * pi).abs();
    canvas.drawCircle(const Offset(320, 96), 40, _fill(const Color(0xFFFDE047).withValues(alpha: 0.25 * glow)));
    canvas.drawCircle(const Offset(320, 96), 30, _fill(const Color(0xFFFDE047)));
    canvas.drawCircle(const Offset(320, 96), 30, _stroke(const Color(0xFFCA8A04), 5));
    final base = RRect.fromLTRBR(306, 124, 334, 142, const Radius.circular(5));
    canvas.drawRRect(base, _fill(const Color(0xFF94A3B8)));
    canvas.drawRRect(base, _stroke(const Color(0xFF475569), 4));
    _arc2(canvas, 312, 94, 320, 82, 328, 94, 4, const Color(0xFFCA8A04));
    final rays = _stroke(const Color(0xFFFACC15).withValues(alpha: glow), 5);
    canvas.drawLine(const Offset(320, 50), const Offset(320, 38), rays);
    canvas.drawLine(const Offset(352, 64), const Offset(362, 56), rays);
    canvas.drawLine(const Offset(288, 64), const Offset(278, 56), rays);
  }

  void _zzz(Canvas canvas) {
    // Each z floats up and fades, one after another.
    for (var i = 0; i < 3; i++) {
      final t = (bob.value + i / 3) % 1;
      final tp = TextPainter(
        text: TextSpan(
          text: 'z',
          style: TextStyle(
            color: (character == MascotCharacter.bima ? _purple : _blue).withValues(alpha: sin(t * pi)),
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
  bool shouldRepaint(_MascotPainter old) =>
      old.mood != mood || old.dark != dark || old.character != character || old.outfit != outfit;
}
