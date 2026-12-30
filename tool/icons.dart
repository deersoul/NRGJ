import 'dart:io';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('build launcher icons', () async {
    Future<void> draw(String path, int pixels) async {
      final recorder = PictureRecorder();
      final c = Canvas(recorder)..scale(pixels / 100);
      Paint fill(int color) => Paint()..color = Color(color);
      c.drawColor(const Color(0xff008677), BlendMode.src);
      c.translate(49, 48);
      c.rotate(.22);
      c.drawPath(
        Path()
          ..moveTo(0, 38)
          ..cubicTo(-6, 32, -27, 10, -27, -5)
          ..arcToPoint(const Offset(27, -5), radius: const Radius.circular(27))
          ..cubicTo(27, 10, 6, 32, 0, 38),
        fill(0xfffffbef),
      );
      c.translate(0, -6);
      c.rotate(-.48);
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-16, -16, 16, 16),
          const Radius.circular(8),
        ),
        fill(0xffff863b),
      );
      for (final d in [
        const Offset(0, 0),
        const Offset(-8, -8),
        const Offset(-8, 8),
        const Offset(8, -8),
        const Offset(8, 8),
      ]) {
        c.drawCircle(d, 2.65, fill(0xffffffff));
      }
      final image = await recorder.endRecording().toImage(pixels, pixels);
      final data = await image.toByteData(format: ImageByteFormat.png);
      File(path).writeAsBytesSync(data!.buffer.asUint8List());
      image.dispose();
    }

    for (final e in {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    }.entries) {
      await draw(
        'android/app/src/main/res/mipmap-${e.key}/ic_launcher.png',
        e.value,
      );
    }
    for (final size in [192, 512]) {
      await draw('web/icons/Icon-$size.png', size);
      await draw('web/icons/Icon-maskable-$size.png', size);
    }
    await draw('web/favicon.png', 48);
    const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    for (final i in jsonDecode(
      File('$ios/Contents.json').readAsStringSync(),
    )['images']) {
      await draw(
        '$ios/${i["filename"]}',
        (double.parse(i['size'].split('x')[0]) * int.parse(i['scale'][0]))
            .round(),
      );
    }
  });
}
