import 'package:bim_app/widgets/mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mascot_render.dart';

void main() {
  testWidgets('dance previews can start, stop and respect reduced motion', (tester) async {
    Future<void> show({bool loop = false, bool reduced = false}) => tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              Mascot(size: 120, dance: 'joget', danceLoop: loop),
              const Mascot(size: 120, dance: ''),
            ],
          ),
        ),
      ),
    );
    await show();
    await show(loop: true);
    await tester.pump(const Duration(milliseconds: 300));
    expect(await mascotPixels(tester), isNot(orderedEquals(await mascotPixels(tester, index: 1))));
    await show();
    expect(await mascotPixels(tester), orderedEquals(await mascotPixels(tester, index: 1)));
    await show(loop: true);
    await tester.pump(const Duration(milliseconds: 300));
    await show(loop: true, reduced: true);
    final still = await mascotPixels(tester);
    await tester.tap(find.byType(Mascot).first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(await mascotPixels(tester), orderedEquals(still));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('every character draws every mood and plays one-shot animations', (tester) async {
    final controller = MascotController();
    final kancil = MascotController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Wrap(
            children: [
              Mascot(size: 80, controller: controller),
              for (final character in MascotCharacter.values)
                for (final mood in MascotMood.values) Mascot(character: character, mood: mood, size: 40),
              Mascot(size: 80, character: MascotCharacter.kancil, controller: kancil),
            ],
          ),
        ),
      ),
    );
    kancil.celebrate();
    kancil.wave();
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
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Directionality(textDirection: TextDirection.ltr, child: Mascot()),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
