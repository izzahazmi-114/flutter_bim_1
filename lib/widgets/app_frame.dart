import 'dart:math';

import 'package:flutter/material.dart';

/// Keeps the app phone-shaped on wide screens (tablets, phones on their
/// side): content stays in a centred column at most [maxWidth] wide instead
/// of stretching edge to edge. Screens inside see the column's width as the
/// screen width, so layouts that size themselves to the screen still fit.
class AppFrame extends StatelessWidget {
  const AppFrame({super.key, required this.child});

  static const maxWidth = 640.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= maxWidth) return child;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: SizedBox(
          width: maxWidth,
          child: MediaQuery(
            data: media.copyWith(size: Size(min(media.size.width, maxWidth), media.size.height)),
            child: ClipRect(child: child),
          ),
        ),
      ),
    );
  }
}
