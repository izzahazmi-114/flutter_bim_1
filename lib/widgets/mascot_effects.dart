part of 'mascot.dart';

/// Animated, code-drawn decorations selected in the Effects shop category.
extension _FloatingEffectPainter on _MascotPainter {
  void _paintFloatingEffect(Canvas canvas, String id) {
    final effect = BimoEffect.byId(id);
    if (effect == null) return;
    final t = effects.value;
    switch (id) {
      case 'effect_blackhole':
        _blackHole(canvas, t);
        return;
      case 'effect_cosmic':
        _cosmicStorm(canvas, t);
        return;
      case 'effect_pixel':
        _pixelGlitch(canvas, t);
        return;
      case 'effect_portal':
        _portals(canvas, t);
        return;
      case 'effect_meteor':
        _meteors(canvas, t);
        return;
    }

    final count = switch (id) {
      'effect_snow' || 'effect_magic' || 'effect_sakura' => 18,
      'effect_cloudy' || 'effect_eyes' || 'effect_dragon' => 5,
      _ => 9,
    };
    for (var i = 0; i < count; i++) {
      final seed = i * 2.399963;
      final speed = effect.motion == EffectMotion.fall ? 3 : 2;
      final progress = (t * speed + i / count) % 1;
      final angle = t * 2 * pi + seed;
      final lane = 26.0 + (i * 137 % 348);
      final position = switch (effect.motion) {
        EffectMotion.rise => Offset(lane + sin(angle * 2) * 18, 452 - progress * 425),
        EffectMotion.fall => Offset(lane + sin(angle * 2) * 22, 24 + progress * 418),
        EffectMotion.orbit || EffectMotion.spin => Offset(200 + cos(angle) * 168, 234 + sin(angle) * 180),
        EffectMotion.dash => Offset(22 + progress * 356, 50 + (i * 71 % 365) + sin(angle * 2) * 18),
        EffectMotion.float => Offset(200 + cos(seed) * (142 + sin(angle * 2) * 24), 235 + sin(seed) * 177 + sin(angle * 3) * 16),
        EffectMotion.pulse => Offset(lane, 44.0 + (i * 97 % 373)),
      };
      // Fade at the ends of each journey so particles never visibly teleport.
      final fade = sin(progress * pi).clamp(0.0, 1.0);
      final depth = .7 + .3 * (sin(angle) + 1) / 2;
      final pulse = .8 + .2 * sin(angle * 4);
      final size = (id == 'effect_cloudy' ? 42.0 : 31.0) * depth;
      final rotation = effect.motion == EffectMotion.spin || id == 'effect_coins'
          ? angle * 2 : sin(angle * 2) * .22;
      final tint = [const Color(0xFFA78BFA), const Color(0xFF67E8F9), const Color(0xFFF9A8D4)][i % 3];
      if (id == 'effect_magic' || id == 'effect_crystal' || id == 'effect_dragon' || id == 'effect_twinkle') {
        _effectHalo(canvas, position, size * 1.2, tint, fade * .3);
        for (var j = 1; j <= 4; j++) {
          final tail = position + Offset(-j * 5.0, sin(angle * 3 - j * .3) * 9 + j * 4);
          canvas.drawCircle(tail, 2.5 - j * .4, _fill(tint.withValues(alpha: fade * (1 - j / 5))));
        }
      }
      canvas.save();
      canvas.translate(position.dx, position.dy);
      canvas.rotate(rotation);
      canvas.scale(depth * pulse);
      if (!_effectMotif(canvas, id, size, angle, tint.withValues(alpha: fade), i)) {
        final symbol = switch (id) {
          'effect_royal' => i.isEven ? '👑' : '💎',
          'effect_dragon' => i == 0 ? '🐉' : '✦',
          _ => effect.emoji,
        };
        _effectGlyph(canvas, symbol, Offset.zero, size, opacity: fade * .95);
      }
      canvas.restore();
    }
  }

  void _effectHalo(Canvas canvas, Offset center, double radius, Color color, double alpha) {
    canvas.drawCircle(center, radius, Paint()..shader = RadialGradient(colors: [
      color.withValues(alpha: alpha), color.withValues(alpha: 0),
    ]).createShader(Rect.fromCircle(center: center, radius: radius)));
  }

  /// Small vector illustrations keep their animation crisp at every mascot size.
  bool _effectMotif(Canvas canvas, String id, double size, double phase, Color tint, int index) {
    final r = size / 2;
    final alpha = tint.a;
    Color ink(int value) => Color(value).withValues(alpha: alpha);
    switch (id) {
      case 'effect_butterfly':
        final flap = .25 + .75 * sin(phase * 12).abs();
        canvas.save();
        canvas.scale(flap, 1);
        for (final side in [-1.0, 1.0]) {
          canvas.drawOval(Rect.fromCenter(center: Offset(side * r * .5, -r * .25), width: r, height: r * 1.35), _fill(tint));
          canvas.drawOval(Rect.fromCenter(center: Offset(side * r * .4, r * .5), width: r * .75, height: r * .8), _fill(ink(0xFFF472B6)));
          canvas.drawCircle(Offset(side * r * .6, -r * .35), r * .15, _fill(ink(0xFFFFFFFF)));
        }
        canvas.restore();
        canvas.drawLine(Offset(0, -r * .5), Offset(0, r * .65), _stroke(ink(0xFF433859), 2));
        return true;
      case 'effect_sakura':
        canvas.rotate(phase * 2);
        canvas.scale(.45 + .55 * sin(phase * 3).abs(), 1);
        for (var j = 0; j < 5; j++) {
          canvas.rotate(2 * pi / 5);
          canvas.drawOval(Rect.fromCenter(center: Offset(0, -r * .4), width: r * .65, height: r), _fill(ink(0xFFF9A8D4)));
        }
        canvas.drawCircle(Offset.zero, 2.5, _fill(ink(0xFFFFF1A8)));
        return true;
      case 'effect_love':
        final heart = Path()..moveTo(0, r)..cubicTo(-r * 2, -r * .2, -r, -r * 1.6, 0, -r * .5)
          ..cubicTo(r, -r * 1.6, r * 2, -r * .2, 0, r);
        canvas.drawPath(heart, _fill(ink(0xFFF472B6)));
        canvas.drawOval(Rect.fromLTWH(-r * .65, -r * .55, r * .25, r * .4), _fill(ink(0xFFFFE4F0)));
        return true;
      case 'effect_snow':
        canvas.rotate(phase);
        for (var j = 0; j < 6; j++) {
          canvas.rotate(pi / 3);
          canvas.drawLine(Offset.zero, Offset(0, -r), _stroke(ink(0xFF7DD3FC), 1.8));
          canvas.drawLine(Offset(0, -r * .6), Offset(r * .25, -r * .8), _stroke(ink(0xFFBAE6FD), 1.5));
          canvas.drawLine(Offset(0, -r * .6), Offset(-r * .25, -r * .8), _stroke(ink(0xFFBAE6FD), 1.5));
        }
        return true;
      case 'effect_crystal':
        final crystal = Path()..moveTo(0, -r)..lineTo(r * .65, -r * .3)..lineTo(r * .4, r * .65)..lineTo(0, r)
          ..lineTo(-r * .55, r * .2)..lineTo(-r * .65, -r * .3)..close();
        canvas.drawPath(crystal, _fill(tint));
        canvas.drawPath(Path()..moveTo(0, -r)..lineTo(r * .18, 0)..lineTo(0, r)..lineTo(-r * .35, 0)..close(), _fill(ink(0xFFE0F2FE)));
        _twinkle(canvas, Offset(r * .5, -r * .5), 4, ink(0xFFFFFFFF));
        return true;
      case 'effect_twinkle':
      case 'effect_magic':
        canvas.rotate(phase);
        _twinkle(canvas, Offset.zero, r * .7, id == 'effect_twinkle' ? ink(0xFFFBBF24) : tint);
        _twinkle(canvas, Offset.zero, r * .3, ink(0xFFFFFFFF));
        return true;
      case 'effect_coins':
        canvas.scale(.2 + .8 * sin(phase * 4).abs(), 1);
        canvas.drawCircle(Offset.zero, r, _fill(ink(0xFFD97706)));
        canvas.drawCircle(const Offset(-1, -1), r * .86, _fill(ink(0xFFFBBF24)));
        canvas.drawCircle(Offset.zero, r * .64, _stroke(ink(0xFFFFF3B0), 1.6));
        canvas.drawLine(Offset(0, -r * .4), Offset(0, r * .4), _stroke(ink(0xFFFFF3B0), 3));
        return true;
      case 'effect_cloudy':
        for (final dot in [Offset(-r * .55, 0), Offset(0, -r * .3), Offset(r * .55, 0)]) {
          canvas.drawCircle(dot + const Offset(0, 3), r * .55, _fill(ink(0xFFC4B5FD)));
          canvas.drawCircle(dot, r * .55, _fill(ink(0xFFEFF6FF)));
        }
        return true;
      case 'effect_galaxy':
        canvas.rotate(-.4);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 3, height: r), _stroke(tint, 3));
        canvas.drawCircle(Offset.zero, r * .8, _fill(ink(0xFF818CF8)));
        canvas.drawArc(Rect.fromCenter(center: Offset.zero, width: r * 3, height: r), 0, pi, false, _stroke(ink(0xFFF9A8D4), 3));
        canvas.drawCircle(Offset(-r * .25, -r * .3), r * .2, _fill(ink(0xFFC4B5FD)));
        return true;
      default:
        return false;
    }
  }

  void _effectGlyph(Canvas canvas, String glyph, Offset center, double size,
      {double opacity = 1, double scale = 1, double rotation = 0, Color? color}) {
    final painter = TextPainter(
      text: TextSpan(text: glyph, style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w900)),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.scale(scale);
    if (opacity < 1) {
      canvas.saveLayer(
        Rect.fromCenter(center: Offset.zero, width: size * 2.5, height: size * 2.5),
        Paint()..color = Colors.white.withValues(alpha: opacity),
      );
    }
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    if (opacity < 1) canvas.restore();
    canvas.restore();
    painter.dispose();
  }

  void _blackHole(Canvas canvas, double t) {
    const center = Offset(312, 113);
    _effectHalo(canvas, center, 76, const Color(0xFF8B5CF6), .45);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-.35);
    for (var ring = 0; ring < 5; ring++) {
      final rect = Rect.fromCenter(center: Offset.zero, width: 90.0 + ring * 7, height: 29.0 + ring * 4);
      canvas.drawArc(rect, t * 4 * pi + ring * .6, pi * 1.5, false,
        _stroke([const Color(0xFFA78BFA), const Color(0xFFF9A8D4), const Color(0xFF67E8F9)][ring % 3].withValues(alpha: .7 - ring * .1), 2));
    }
    canvas.restore();
    canvas.drawCircle(center, 33, Paint()..shader = RadialGradient(colors: [
      const Color(0xFF020617), const Color(0xFF312E81), const Color(0xFFA855F7).withValues(alpha: .1),
    ]).createShader(Rect.fromCircle(center: center, radius: 33)));
    for (var i = 0; i < 16; i++) {
      final p = (t * 2 + i / 16) % 1;
      final a = p * 4 * pi + i;
      final radius = 88 * (1 - p) + 12;
      for (var j = 1; j < 7; j++) {
        final tailAngle = a - j * .08;
        final tailRadius = radius + j * 1.6;
        canvas.drawCircle(center + Offset(cos(tailAngle) * tailRadius, sin(tailAngle) * tailRadius * .65),
          1.8 - j * .18, _fill(const Color(0xFFC4B5FD).withValues(alpha: sin(p * pi) * (1 - j / 7))));
      }
      _twinkle(canvas, center + Offset(cos(a) * radius, sin(a) * radius * .65), 5 * (1 - p) + 2,
          const Color(0xFFFDE68A).withValues(alpha: .3 + .7 * (1 - p)));
    }
  }

  void _cosmicStorm(Canvas canvas, double t) {
    for (var j = 0; j < 36; j++) {
      final angle = t * 2 * pi + j * 2.4;
      final center = Offset(200 + cos(angle) * (110 + j % 5 * 14), 235 + sin(angle) * 190);
      _twinkle(canvas, center, 1.5 + 2 * pow(sin(angle * 3), 2).toDouble(),
        const Color(0xFFE0E7FF).withValues(alpha: .35 + .6 * sin(angle).abs()));
    }
    for (var i = 0; i < 4; i++) {
      final center = Offset(45 + i * 104 + sin(t * 2 * pi + i) * 13, 105 + (i % 2) * 215);
      final color = [const Color(0xFF8B5CF6), const Color(0xFF38BDF8), const Color(0xFFF472B6), const Color(0xFF6366F1)][i];
      canvas.drawCircle(center, 66, Paint()..shader = RadialGradient(colors: [color.withValues(alpha: .28), color.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: center, radius: 66)));
      _twinkle(canvas, center + Offset(sin(t * 2 * pi + i) * 25, -20), 8, Colors.white.withValues(alpha: .75));
    }
  }

  void _pixelGlitch(Canvas canvas, double t) {
    const colors = [Color(0xFF22D3EE), Color(0xFFF472B6), Color(0xFFFACC15), Color(0xFFA78BFA)];
    for (var i = 0; i < 18; i++) {
      if ((t * 12 + i * 1.7).floor().isOdd) continue;
      final x = 22.0 + (i * 73 % 355) + sin(t * 12 + i) * 7;
      final y = 38.0 + (i * 97 % 392);
      final side = 5.0 + (i % 3) * 3;
      canvas.drawRect(Rect.fromLTWH(x, y, side, side), _fill(colors[i % colors.length].withValues(alpha: .8)));
    }
  }

  void _portals(Canvas canvas, double t) {
    for (final (i, center) in const [(0, Offset(51, 240)), (1, Offset(348, 217))]) {
      final color = i == 0 ? const Color(0xFFA855F7) : const Color(0xFF22D3EE);
      final pulse = .88 + .12 * sin(t * 4 * pi + i * pi);
      _effectHalo(canvas, center, 64, color, .28);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(i == 0 ? -.2 : .2);
      canvas.scale(pulse * .65, pulse);
      canvas.drawCircle(Offset.zero, 43, _fill(const Color(0xFF1E1B4B).withValues(alpha: .65)));
      for (var ring = 0; ring < 4; ring++) {
        final radius = 33.0 + ring * 4;
        final start = t * 8 * pi * (i == 0 ? 1 : -1) + ring * 1.8;
        canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: radius), start, pi * 1.4, false,
          _stroke(ring.isEven ? color : const Color(0xFFE0F2FE), ring == 3 ? 3 : 1.5));
      }
      for (var j = 0; j < 18; j++) {
        final phase = (t * 3 + j / 18) % 1;
        final angle = j * 2.4 + t * 4 * pi;
        final radius = 44 + phase * 18;
        canvas.drawCircle(Offset(cos(angle) * radius, sin(angle) * radius), 2 * (1 - phase),
          _fill(color.withValues(alpha: 1 - phase)));
      }
      canvas.restore();
    }
  }

  void _meteors(Canvas canvas, double t) {
    const colors = [Color(0xFF67E8F9), Color(0xFFC4B5FD), Color(0xFFFDE68A)];
    for (var i = 0; i < 7; i++) {
      final p = (t * 3 + i / 7) % 1;
      final head = Offset(-60 + p * 535, 25 + (i * 67 % 310) + p * 105);
      final opacity = sin(p * pi);
      final color = colors[i % 3];
      for (var j = 20; j > 0; j--) {
        canvas.drawCircle(head + Offset(-j * 4.0, -j * 1.8), 3.5 * (1 - j / 22),
          _fill(color.withValues(alpha: opacity * (1 - j / 21) * .65)));
      }
      _effectHalo(canvas, head, 18, color, opacity * .5);
      _twinkle(canvas, head, 6, Colors.white.withValues(alpha: opacity));
    }
  }
}
