// Renders the app icon from the Bimo mascot (lib/widgets/mascot.dart):
//   assets/icon/app_icon.png        full icon (Bimo on the brand background)
//   assets/icon/app_icon_fg.png     Android adaptive icon foreground
//
//   flutter test tool/render_app_icon.dart
//   dart run flutter_launcher_icons
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bim_app/theme/app_theme.dart';
import 'package:bim_app/widgets/mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = 1024.0;

Future<void> _render(WidgetTester tester, Widget icon, String path) async {
  tester.view.physicalSize = const Size(_size, _size);
  tester.view.devicePixelRatio = 1;
  final key = GlobalKey();
  await tester.pumpWidget(
    MediaQuery(
      // Still image: no bobbing.
      data: const MediaQueryData(disableAnimations: true),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(key: key, child: SizedBox.square(dimension: _size, child: icon)),
      ),
    ),
  );
  await tester.pump();
  await tester.runAsync(() async {
    final image = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// Bimo, happy, centred and a little low (its shadow sits under it).
Widget _bimo(double height) => Center(
  child: Padding(
    padding: EdgeInsets.only(top: height * 0.06),
    child: Mascot(size: height, mood: MascotMood.happy),
  ),
);

void main() {
  testWidgets('render app icon', (tester) async {
    // Full icon for older Android, iOS and web: soft sky-to-white background.
    await _render(
      tester,
      DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.2),
            radius: 0.9,
            colors: [Colors.white, BimColors.lightBlue, Color(0xFFBAE6FD)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: _bimo(_size * 0.88),
      ),
      'assets/icon/app_icon.png',
    );
    // Adaptive foreground: launchers crop to the middle ~66%, so Bimo is smaller.
    await _render(tester, _bimo(_size * 0.6), 'assets/icon/app_icon_fg.png');
  });
}
