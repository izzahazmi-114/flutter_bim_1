import 'package:flutter/material.dart';

import '../models/sign.dart';

/// Example image of a sign, bundled or downloaded from Supabase Storage.
class SignImage extends StatelessWidget {
  const SignImage(this.sign, {super.key, this.width, this.height, this.fit});

  final Sign sign;
  final double? width;
  final double? height;
  final BoxFit? fit;

  @override
  Widget build(BuildContext context) {
    return Image(
      image: sign.imageProvider,
      width: width,
      height: height,
      fit: fit,
      // Offline and the image isn't cached yet.
      errorBuilder: (context, _, _) => SizedBox(
        width: width,
        height: height,
        child: const Center(child: Icon(Icons.image_not_supported_outlined)),
      ),
    );
  }
}
