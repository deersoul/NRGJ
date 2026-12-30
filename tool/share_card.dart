// Run with flutter test tool/share_card.dart to export the social preview.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nrgj/design.dart';

void main() {
  for (final course in [false, true]) {
    final file = course ? 'course-card-v1.png' : 'trip-card-v2.png';
    testWidgets('export $file using the app banner', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(600, 300);
      final key = GlobalKey();
      await t.runAsync(() async {
        for (final entry in {
          'Jua': 'assets/fonts/Jua-Regular.ttf',
          'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
        }.entries) {
          await (FontLoader(
            entry.key,
          )..addFont(rootBundle.load(entry.value))).load();
        }
      });
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: key,
            child: Landscape(
              Padding(
                padding: const EdgeInsets.only(left: 39, top: 34),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Logo(),
                    const SizedBox(height: 24),
                    Text.rich(
                      TextSpan(
                        text: course ? '함께 떠날\n' : '오늘의 여행\n',
                        children: [
                          TextSpan(
                            text: course ? '여행 코스' : '코스 뽑기',
                            style: const TextStyle(color: teal),
                          ),
                        ],
                      ),
                      style: const TextStyle(
                        fontFamily: 'Jua',
                        fontSize: 57,
                        height: 1.09,
                        color: ink,
                        letterSpacing: -1.6,
                      ),
                    ),
                  ],
                ),
              ),
              height: 300,
            ),
          ),
        ),
      );
      await t.runAsync(
        () => precacheImage(
          const AssetImage('assets/coast.png'),
          key.currentContext!,
        ),
      );
      await t.pumpAndSettle();
      await t.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 4 / 3);
        expect(image.width, 800);
        expect(image.height, 400);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('web/$file').writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    });
  }
}
