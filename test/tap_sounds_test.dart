import 'package:bim_app/services/app_settings.dart';
import 'package:bim_app/services/sfx.dart';
import 'package:bim_app/widgets/tap_sounds.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.instance.init(await SharedPreferences.getInstance());
    Sfx.debugTaps.clear();
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TapSounds(
          child: Scaffold(
            body: ListView(
              children: [
                SizedBox(
                  height: 100,
                  child: Card(child: InkWell(key: const Key('card'), onTap: () {}, child: const Text('A card'))),
                ),
                Align(child: IconButton(key: const Key('icon'), onPressed: () {}, icon: const Icon(Icons.add))),
                const Text('Just text'),
                const FilledButton(key: Key('disabled'), onPressed: null, child: Text('Off')),
                GestureDetector(
                  key: const Key('plain'),
                  onTap: () {},
                  child: Container(height: 90, color: Colors.blue),
                ),
                // An answer: plays its own sound, so no click as well.
                SizedBox(
                  height: 100,
                  child: InkWell(key: const Key('answer'), onTap: () => Sfx.play(Sound.correct), child: const Text('B')),
                ),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('cards pop, small buttons tick, and everything else is quiet', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('card')));
    await tester.tap(find.byKey(const Key('icon')));
    await tester.tap(find.byKey(const Key('plain')));
    expect(Sfx.debugTaps, [false, true, false]);

    Sfx.debugTaps.clear();
    await tester.tap(find.text('Just text'));
    await tester.tap(find.byKey(const Key('disabled')));
    await tester.tap(find.byKey(const Key('answer')));
    await tester.drag(find.byKey(const Key('card')), const Offset(0, -300));
    await tester.longPress(find.byKey(const Key('plain')));
    await tester.pumpAndSettle();
    expect(Sfx.debugTaps, isEmpty);
  });

  testWidgets('the Sound effects switch turns clicks off', (tester) async {
    AppSettings.instance.soundEffects = false;
    await pump(tester);
    await tester.tap(find.byKey(const Key('card')));
    expect(Sfx.debugTaps, isEmpty);
  });
}
