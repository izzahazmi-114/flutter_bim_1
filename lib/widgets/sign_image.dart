import 'package:flutter/material.dart';

import '../models/sign.dart';

/// Example image of a sign, bundled or downloaded from Supabase Storage.
class SignImage extends StatelessWidget {
  const SignImage(this.sign, {super.key, this.width, this.height, this.fit, this.decodeWidth});

  final Sign sign;
  final double? width;
  final double? height;
  final BoxFit? fit;

  /// Decode at about this logical width (thumbnails), instead of the full
  /// photo, to save memory and keep scrolling smooth on slower phones.
  final double? decodeWidth;

  @override
  Widget build(BuildContext context) {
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
