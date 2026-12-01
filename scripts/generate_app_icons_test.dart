import 'dart:io';
import 'dart:ui' as ui;

import 'package:brutal_wallz/components/brutal_logo_mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _renderToPng({
  required String outputPath,
  required int sizePx,
  required bool showBackground,
  required double cardInsetRatio,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final painter = BrutalLogoPainter(
    shadowProgress: 1.0,
    showBackground: showBackground,
    backgroundColor: const Color(0xFFFDE047),
    cardInsetRatio: cardInsetRatio,
  );
  painter.paint(canvas, Size(sizePx.toDouble(), sizePx.toDouble()));
  final picture = recorder.endRecording();
  final image = await picture.toImage(sizePx, sizePx);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  if (byteData == null) {
    throw StateError('Failed to encode PNG for $outputPath');
  }
  final file = File(outputPath);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(byteData.buffer.asUint8List());
}

void main() {
  test('Generate Brutal Wallz icon and splash PNG assets', () async {
    await _renderToPng(
      outputPath: 'assets/icon/app_icon.png',
      sizePx: 1024,
      showBackground: true,
      cardInsetRatio: 0.14,
    );

    await _renderToPng(
      outputPath: 'assets/icon/app_icon_foreground.png',
      sizePx: 1024,
      showBackground: false,
      cardInsetRatio: 0.22,
    );

    await _renderToPng(
      outputPath: 'assets/icon/splash_icon.png',
      sizePx: 512,
      showBackground: false,
      cardInsetRatio: 0.18,
    );

    await _renderToPng(
      outputPath: 'android/app/src/main/res/drawable-xxxhdpi/splash_icon.png',
      sizePx: 512,
      showBackground: false,
      cardInsetRatio: 0.18,
    );

    await _renderToPng(
      outputPath: 'android/app/src/main/res/drawable-xxhdpi/splash_icon.png',
      sizePx: 384,
      showBackground: false,
      cardInsetRatio: 0.18,
    );

    await _renderToPng(
      outputPath: 'android/app/src/main/res/drawable-xhdpi/splash_icon.png',
      sizePx: 256,
      showBackground: false,
      cardInsetRatio: 0.18,
    );
  });
}
