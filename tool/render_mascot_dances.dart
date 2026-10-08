// flutter test tool/render_mascot_dances.dart
// Writes an animated, self-contained HTML preview and a pose sheet to
// build/mascot_dances/. Uses the real Flutter painter, including accessories.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bim_app/widgets/mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _dances = ['hop', 'shimmy', 'robot', 'joget', 'moonwalk', 'twirl'];
const _durations = [1800, 1800, 2400, 2600, 2400, 2200];
const _frames = 32;
const _width = 220.0, _height = 260.0;

void main() {
  testWidgets('render dance choreography', (tester) async {
    // Widget tests otherwise draw labels using the block-shaped Ahem font.
    await tester.runAsync(() async {
      final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
      final font = File('${artifacts.path}/material_fonts/Roboto-Regular.ttf');
      if (font.existsSync()) {
        final loader = FontLoader('PreviewSans')..addFont(Future.value(ByteData.sublistView(await font.readAsBytes())));
        await loader.load();
      }
    });
    tester.view.physicalSize = const Size(_width, _height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (var row = 0; row < _dances.length; row++) {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: const Color(0xFFF1F5F9),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Text(
                    _dances[row],
                    style: const TextStyle(
                      fontFamily: 'PreviewSans',
                      fontSize: 16,
                      color: Color(0xFF334155),
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Mascot(
                    key: ValueKey(row),
                    size: 216,
                    dance: _dances[row],
                    danceLoop: true,
                    mood: MascotMood.happy,
                    outfits: const ['watch', 'sneakers'],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      for (var frame = 0; frame < _frames; frame++) {
        if (frame > 0) await tester.pump(Duration(microseconds: (_durations[row] * 1000 / _frames).round()));
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final image = await boundary.toImage();
          canvas.drawImage(image, Offset(frame * _width, row * _height), Paint());
          image.dispose();
        });
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      final directory = Directory('build/mascot_dances')..createSync(recursive: true);
      final picture = recorder.endRecording();
      final atlas = await picture.toImage((_width * _frames).toInt(), (_height * _dances.length).toInt());
      picture.dispose();
      final bytes = (await atlas.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final sheetRecorder = ui.PictureRecorder();
      final sheet = Canvas(sheetRecorder);
      for (var row = 0; row < _dances.length; row++) {
        for (var col = 0; col < 4; col++) {
          sheet.drawImageRect(
            atlas,
            Rect.fromLTWH((2 + col * 8) * _width, row * _height, _width, _height),
            Rect.fromLTWH(col * _width, row * _height, _width, _height),
            Paint(),
          );
        }
      }
      final sheetPicture = sheetRecorder.endRecording();
      final contact = await sheetPicture.toImage((_width * 4).toInt(), (_height * _dances.length).toInt());
      File('${directory.path}/poses.png')
          .writeAsBytesSync((await contact.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      sheetPicture.dispose();
      contact.dispose();
      atlas.dispose();
      File('${directory.path}/preview.html').writeAsStringSync('''<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Bimo’s dance studio</title><style>
body{margin:40px;background:#e2e8f0;color:#0f172a;font-family:system-ui}h1{font-size:28px}
main{display:flex;flex-wrap:wrap;gap:20px;max-width:740px}
.dance{width:${_width}px;height:${_height}px;border-radius:20px;background-image:url(data:image/png;base64,${base64Encode(bytes)});animation:move var(--duration) steps($_frames) infinite;background-position-y:var(--row)}
@keyframes move{from{background-position-x:0}to{background-position-x:-${_width * _frames}px}}
button{padding:10px 18px;margin:0 0 24px;border:0;border-radius:8px;cursor:pointer}
.paused .dance{animation-play-state:paused}@media(prefers-reduced-motion:reduce){.dance{animation-play-state:paused}}
</style><h1>Bimo’s dance studio</h1><p>Independent footwork, bending knees, palm motion and finger gestures.</p>
<button onclick="document.body.classList.toggle('paused');this.textContent=document.body.classList.contains('paused')?'Play':'Pause'">Pause</button><main>
${[for (var row = 0; row < _dances.length; row++) '<div class="dance" role="img" aria-label="Bimo dancing ${_dances[row]}" style="--duration:${_durations[row]}ms;--row:-${row * _height}px"></div>'].join('\n')}
</main></html>''');
    });
  });
}
