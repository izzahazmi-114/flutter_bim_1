// flutter test tool/render_shop_collection.dart
// Render the new collection at shop, profile and leaderboard sizes.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bim_app/models/shop_item.dart';
import 'package:bim_app/widgets/mascot.dart';
import 'package:bim_app/widgets/user_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _items = [
  'froghat',
  'dragonhorns',
  'starglasses',
  'satchel',
  'cometcuff',
  'moonboots',
  'fireflies',
  'dragon',
  'candy',
  'jungle',
  'koi',
  'arcade',
  'orbit',
  'dragonscale',
];

void main() {
  testWidgets('render the new wardrobe and frames', (tester) async {
    await tester.runAsync(() async {
      final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
      final font = File('${artifacts.path}/material_fonts/Roboto-Regular.ttf');
      if (font.existsSync()) {
        final loader = FontLoader('PreviewSans')..addFont(Future.value(ByteData.sublistView(await font.readAsBytes())));
        await loader.load();
      }
    });
    tester.view.physicalSize = const Size(960, 1120);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final dark in [false, true]) {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(dark),
          themeAnimationDuration: Duration.zero,
          theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light, fontFamily: 'PreviewSans'),
          home: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: dark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                child: Wrap(
                  children: [
                    for (final id in _items) _card(ShopItem.byId(id)!),
                    _combo('Pond explorer', const ['froghat', 'satchel', 'moonboots', 'fireflies']),
                    _combo('Dragon dancer', const ['dragon', 'moonboots', 'fireflies']),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      // Exercise clothes while joints move, then capture a readable pose.
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shop_collection/${dark ? 'dark' : 'light'}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox());
  });
}

Widget _tile(String title, String subtitle, Widget child) => SizedBox(
  width: 240,
  height: 280,
  child: Column(
    children: [
      const SizedBox(height: 10),
      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      Text(subtitle, style: const TextStyle(fontSize: 12)),
      Expanded(child: Center(child: child)),
    ],
  ),
);

Widget _card(ShopItem item) => _tile(
  item.name,
  '${item.price} coins',
  item.kind == ShopKind.outfit
      ? Mascot(size: 200, outfit: item.id, mood: MascotMood.happy)
      : Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            UserAvatar(name: 'Bimo', size: 112, frame: item.id),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                UserAvatar(name: 'Bimo', size: 40, frame: item.id),
                const SizedBox(width: 14),
                UserAvatar(name: 'Bimo', size: 24, frame: item.id),
              ],
            ),
          ],
        ),
);

Widget _combo(String name, List<String> outfits) => _tile(
  name,
  'Mix & match',
  Mascot(size: 200, outfits: outfits, mood: MascotMood.happy, dance: 'joget', danceLoop: true),
);
