import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/core/widgets/iron_logo.dart';

Future<void> save(ui.Image im, String path) async {
  final data = await im.toByteData(format: ui.ImageByteFormat.png);
  await File(path).writeAsBytes(data!.buffer.asUint8List());
  im.dispose();
}

Future<void> icon(String file, int px, double ratio, {bool bg = true}) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  if (bg) canvas.drawColor(Colors.black, BlendMode.src);
  final size = px * ratio;
  canvas.translate((px - size) / 2, (px - size) / 2);
  const IronMarkPainter().paint(canvas, Size.square(size));
  final pic = rec.endRecording();
  await save(await pic.toImage(px, px), file);
  pic.dispose();
}

void main() {
  testWidgets('Export vector launcher artwork', (tester) async {
    await tester.runAsync(() async {
      const root = 'android/app/src/main/res/mipmap-';
      for (final pair in {
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
      }.entries) {
        await icon('$root${pair.key}/ic_launcher.png', pair.value, .86);
        await icon(
          '$root${pair.key}/iron_foreground.png',
          pair.value * 9 ~/ 4,
          .55,
          bg: false,
        );
      }
      for (final px in [192, 512]) {
        await icon('web/icons/Icon-$px.png', px, .86);
        await icon('web/icons/Icon-maskable-$px.png', px, .73);
      }
      await icon('web/favicon.png', 32, .94);
    });
  });
}
