import 'package:bim_app/widgets/mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Bimo draws every mood and plays one-shot animations', (tester) async {
    final controller = MascotController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Row(children: [
          for (final mood in MascotMood.values) Mascot(mood: mood, size: 80),
          Mascot(size: 80, controller: controller),
        ]),
      ),
    ));
    controller.celebrate();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    controller.wave();
    await tester.tap(find.byType(Mascot).first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(Mascot).first).height, 80);

    // Unmounting cancels the blink timer and animations.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('Bimo stays still when animations are disabled', (tester) async {
    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: Directionality(textDirection: TextDirection.ltr, child: Mascot()),
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
