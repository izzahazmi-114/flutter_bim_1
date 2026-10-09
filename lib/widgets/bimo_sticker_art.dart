import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/bimo_sticker.dart';
import 'mascot.dart';

/// A small, still collectible illustration. It never uses the player's worn
/// outfit or expression, so collecting it does not change the live Bimo.
class BimoStickerArt extends StatelessWidget {
  const BimoStickerArt(this.sticker, {super.key, this.size = 100});

  final BimoSticker sticker;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = switch (sticker.rarity) {
      StickerRarity.common => (const Color(0xFFBFDBFE), const Color(0xFFDBEAFE)),
      StickerRarity.rare => (const Color(0xFFFBCFE8), const Color(0xFFFCE7F3)),
      StickerRarity.epic => (const Color(0xFFDDD6FE), const Color(0xFFEDE9FE)),
      StickerRarity.legendary => (const Color(0xFFFDE68A), const Color(0xFFFEF3C7)),
    };
    final mood = switch (sticker.id) {
      'sticker_omg' || 'sticker_mindblown' => MascotMood.surprised,
      'sticker_sleepy' => MascotMood.sleepy,
      'sticker_angry' || 'sticker_fire' => MascotMood.firedUp,
      'sticker_heartbroken' => MascotMood.sad,
      'sticker_sus' || 'sticker_detective' => MascotMood.thinking,
      'sticker_king' || 'sticker_champion' || 'sticker_perfect' => MascotMood.proud,
      'sticker_crazy' => MascotMood.wink,
      _ => MascotMood.happy,
    };
    final rotate = sticker.id == 'sticker_disco' ? -math.pi / 10 : 0.0;
    final heldProp = const {
      'sticker_approved', 'sticker_champion', 'sticker_heartbroken',
      'sticker_perfect', 'sticker_hungry', 'sticker_detective',
    }.contains(sticker.id);
    return Semantics(
      image: true,
      label: '${sticker.name}, ${sticker.rarity.label} Bimo sticker',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [colors.$1, colors.$2]),
                  borderRadius: BorderRadius.circular(size * .23),
                  border: Border.all(color: Colors.white, width: math.max(2, size * .035)),
                  boxShadow: [BoxShadow(color: colors.$1.withValues(alpha: .55), blurRadius: size * .08, offset: Offset(0, size * .04))],
                ),
              ),
            ),
            Positioned(
              left: size * .14,
              bottom: size * .06,
              child: Opacity(
                opacity: sticker.id == 'sticker_ghost' ? .55 : 1,
                child: Transform.rotate(
                  angle: rotate,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(disableAnimations: true),
                    child: Mascot(size: size * .72, outfit: sticker.outfit, expression: sticker.expression, pet: '', bubble: '', dance: '', mood: mood),
                  ),
                ),
              ),
            ),
            Positioned(
              right: size * .02,
              top: heldProp ? null : size * .01,
              bottom: heldProp ? size * .12 : null,
              child: Transform.rotate(
                angle: math.pi / 12,
                child: Text(sticker.emoji, style: TextStyle(fontSize: size * .31, shadows: const [Shadow(color: Colors.white, blurRadius: 7)])),
              ),
            ),
            if (sticker.id == 'sticker_exe')
              Positioned(bottom: size * .05, right: size * .02, child: _stamp('ERROR', size)),
            if (sticker.id == 'sticker_perfect')
              Positioned(bottom: size * .05, right: size * .02, child: _stamp('100%', size)),
            if (sticker.id == 'sticker_space')
              Positioned(bottom: size * .05, right: size * .02, child: Text('✦', style: TextStyle(color: Colors.white, fontSize: size * .2))),
            if (sticker.id == 'sticker_fire')
              Positioned(left: size * .01, bottom: size * .08, child: Text('🔥', style: TextStyle(fontSize: size * .21))),
            if (sticker.id == 'sticker_party' || sticker.id == 'sticker_mindblown')
              Positioned(left: size * .03, top: size * .01, child: Text('✦', style: TextStyle(color: const Color(0xFFF97316), fontSize: size * .22))),
          ],
        ),
      ),
    );
  }

  Widget _stamp(String label, double size) => Container(
        padding: EdgeInsets.symmetric(horizontal: size * .04, vertical: size * .01),
        decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(4)),
        child: Text(label, style: TextStyle(color: Colors.white, fontSize: size * .09, fontWeight: FontWeight.w900)),
      );
}
