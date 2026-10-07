import 'package:flutter/material.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/sign_motion.dart';
import '../theme/learn_style.dart';
import 'sign_motion_view.dart';

/// Example image of a sign, bundled or downloaded from Supabase Storage.
/// Words without a photo show a recording from the BIM-SIGN dataset as a
/// moving figure (still in thumbnails), or a card with the word if there is
/// no recording either.
class SignImage extends StatelessWidget {
  const SignImage(this.sign, {super.key, this.width, this.height, this.fit, this.decodeWidth, this.color});

  final Sign sign;
  final double? width;
  final double? height;
  final BoxFit? fit;

  /// Decode at about this logical width (thumbnails), instead of the full
  /// photo, to save memory and keep scrolling smooth on slower phones.
  final double? decodeWidth;

  /// Background for a moving figure or word card, instead of its topic's
  /// colour (e.g. when the colour would give away the topic in a game).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (!sign.hasImage) return _NoPhoto(sign, width: width, height: height, color: color);
    final px = decodeWidth == null ? null : (decodeWidth! * MediaQuery.devicePixelRatioOf(context)).round();
    return Image(
      image: ResizeImage.resizeIfNeeded(px, null, sign.imageProvider),
      width: width,
      height: height,
      fit: fit,
      gaplessPlayback: true,
      // Offline and the image isn't cached yet.
      errorBuilder: (context, _, _) => SizedBox(
        width: width,
        height: height,
        child: const Center(child: Icon(Icons.image_not_supported_outlined)),
      ),
    );
  }
}

/// Recording if there is one, otherwise the text card.
class _NoPhoto extends StatelessWidget {
  const _NoPhoto(this.sign, {this.width, this.height, this.color});

  final Sign sign;
  final double? width;
  final double? height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (sign.mode != SignMode.word) return _TextCard(sign, width: width, height: height, color: color);
    Widget view(SignMotion? motion) {
      if (motion == null) return _TextCard(sign, width: width, height: height, color: color);
      return SizedBox(
        width: width,
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 200.0;
            final card = SignMotionView(
              motion: motion,
              color: color ?? LearnStyle.topic(sign.topicTitle).color,
              // Big pictures play the sign; thumbnails stay still.
              animate: w >= 120,
            );
            if (constraints.maxHeight.isFinite) return card;
            return SizedBox(width: w, height: w, child: card);
          },
        ),
      );
    }

    if (SignMotion.isLoaded(sign.label)) return view(SignMotion.loaded(sign.label));
    return FutureBuilder<SignMotion?>(
      future: SignMotion.load(sign.label),
      builder: (context, snap) => view(snap.data),
    );
  }
}

/// Stand-in for a missing picture: the word on its topic's colour, scaled to
/// whatever size the picture would have been (a 36 px thumbnail or a full card).
class _TextCard extends StatelessWidget {
  const _TextCard(this.sign, {this.width, this.height, this.color});

  final Sign sign;
  final double? width;
  final double? height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = sign.mode == SignMode.word ? LearnStyle.topic(sign.topicTitle) : LearnStyle.of(sign.mode);
    final base = color ?? style.color;
    final text = sign.mode == SignMode.word ? sign.malay : sign.label;
    return SizedBox(
      width: width,
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 200.0;
          final small = w < 72;
          final card = DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [base.withValues(alpha: 0.85), base],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(small ? 4 : w * 0.08),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (!small) ...[
                    Icon(Icons.back_hand_rounded, color: Colors.white.withValues(alpha: 0.9), size: w * 0.18),
                    SizedBox(height: w * 0.04),
                  ],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        small ? text.split(' ').map((p) => p[0]).join().toUpperCase() : text,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 40),
                      ),
                    ),
                  ),
                  if (!small && w > 140) ...[
                    SizedBox(height: w * 0.03),
                    Text(
                      'Picture coming soon',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          );
          // With no height to fill (e.g. straight in a list), be square like a photo would.
          if (constraints.maxHeight.isFinite) return card;
          return SizedBox(width: w, height: w, child: card);
        },
      ),
    );
  }
}
