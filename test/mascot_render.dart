import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bim_app/widgets/mascot.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Captures the actual painted mascot, including movements within its canvas.
Future<Uint8List> mascotPixels(WidgetTester tester, {int index = 0}) async {
  final boundary = find.descendant(of: find.byType(Mascot).at(index), matching: find.byType(RepaintBoundary));
  return (await tester.runAsync(() async {
    final image = await tester.renderObject<RenderRepaintBoundary>(boundary).toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
    image.dispose();
    return bytes;
  }))!;
}
