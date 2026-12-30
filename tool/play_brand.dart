import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// flutter test tool/play_brand.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('export Android launcher and Play artwork', () async {
    final version = RegExp(
      r'^version: ([^+]+)\+',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    final out = 'dist/$version/google-play/01-brand';
    Directory(out).createSync(recursive: true);
    for (final f in {
      'Jua': 'Jua-Regular.ttf',
      'Pretendard': 'Pretendard-Bold.otf',
    }.entries) {
      await (FontLoader(
        f.key,
      )..addFont(rootBundle.load('assets/fonts/${f.value}'))).load();
    }
    Future<void> export(
      String name,
      String file,
      int w,
      int h, {
      bool banner = false,
    }) async {
      final codec = await ui.instantiateImageCodec(
        File('tool/artwork/$name.png').readAsBytesSync(),
        targetWidth: w,
        targetHeight: h,
      );
      final art = (await codec.getNextFrame()).image;
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      canvas.drawImage(art, Offset.zero, Paint());
      if (banner) {
        void label(String s, String face, double size, double y, Paint paint) {
          final text = TextPainter(
            text: TextSpan(
              text: s,
              style: TextStyle(
                fontFamily: face,
                fontSize: size,
                height: 1,
                letterSpacing: -size * .025,
                foreground: paint,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          text.paint(canvas, Offset(294 - text.width / 2, y));
          text.dispose();
        }

        label(
          '놀러가자',
          'Jua',
          117,
          112,
          Paint()
            ..color = const Color(0xfffffff4)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 11
            ..strokeJoin = StrokeJoin.round,
        );
        label(
          '놀러가자',
          'Jua',
          117,
          112,
          Paint()..color = const Color(0xff083f50),
        );
        label(
          '내 취향대로 뽑는 랜덤 여행 코스',
          'Pretendard',
          31,
          248,
          Paint()..color = const Color(0xff00645e),
        );
      }
      final picture = rec.endRecording();
      final image = await picture.toImage(w, h);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(file).writeAsBytesSync(png!.buffer.asUint8List());
      picture.dispose();
      image.dispose();
      art.dispose();
      codec.dispose();
    }

    for (final e in {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    }.entries) {
      await export(
        'van',
        'android/app/src/main/res/mipmap-${e.key}/ic_launcher.png',
        e.value,
        e.value,
      );
    }
    await export('van', '$out/NRGJ-icon-512.png', 512, 512);
    await export(
      'coast-3d',
      '$out/NRGJ-feature-1024x500.png',
      1024,
      500,
      banner: true,
    );
  });
}
