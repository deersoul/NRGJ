// Opt-in rendering with live TourAPI data. Start tool/serve.py first.
// flutter test test/play_screenshots.dart --dart-define=TOUR_SERVER=http://127.0.0.1:8732
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nrgj/catalog.dart';
import 'package:nrgj/planner.dart';
import 'package:nrgj/store.dart';
import 'package:nrgj/main.dart';
import 'package:nrgj/trip_page.dart';
import 'package:nrgj/tour_details.dart';
import 'package:nrgj/options.dart';

class _PreviewNetwork extends HttpOverrides {}

void main() {
  testWidgets('Google Play screenshots', (t) async {
    loadCatalog(File('assets/tour.json').readAsStringSync());
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final j = Journal(prefs, Planner(Random(24)))..needsOrigin = false;
    await t.runAsync(() async {
      for (final family in ['Pretendard', 'Jua', 'MaterialIcons']) {
        final loader = FontLoader(family);
        if (family == 'MaterialIcons') {
          loader.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        } else if (family == 'Jua') {
          loader.addFont(rootBundle.load('assets/fonts/Jua-Regular.ttf'));
        } else {
          for (final face in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
            loader.addFont(
              rootBundle.load('assets/fonts/Pretendard-$face.otf'),
            );
          }
        }
        await loader.load();
      }
    });
    final options = Options()
      ..setDeparture('강릉')
      ..target = '강릉';
    final trip =
        Iterable.generate(
          150,
          (i) => Planner(Random(i)).draw(options, {})!,
        ).firstWhere(
          (tr) =>
              tr.stops.length == 4 &&
              tr.stops.every((s) => s.spot.photo != null) &&
              tr.stops.take(3).map((s) => s.spot.type).toSet().containsAll([
                0,
                1,
                2,
              ]),
        );
    j.options = options;
    final version = RegExp(
      r'^version: ([^+]+)\+',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    final root = 'dist/$version/google-play';
    const phone = ('02-phone', 1080, 1920, 2.25);
    const tablet = ('04-tablet-7', 1440, 2560, 2.4);
    const square = ('03-foldable', 1440, 1440, 1.95);
    const wide = ('03-foldable', 1920, 1440, 2.16);
    const outer = ('03-foldable', 1200, 1920, 2.4);
    const inner = ('03-foldable', 1440, 1920, 2.0);
    t.view.devicePixelRatio = phone.$4;
    t.view.physicalSize = const Size(1080, 1920);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: TravelApp(j)));
    await t.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/coast.png'),
        key.currentContext!,
      );
    });
    await t.pumpAndSettle();

    Future<void> take(
      String label,
      List<(String, int, int, double)> devices, {
      Finder? align,
    }) async {
      for (final (folder, w, h, dpr) in devices) {
        t.view.physicalSize = Size(w.toDouble(), h.toDouble());
        t.view.devicePixelRatio = dpr;
        await t.pumpAndSettle();
        if (align != null) {
          final pos = t
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position;
          final top = t.getTopLeft(align).dy;
          final goal = label == '03-food'
              ? 134.0
              : (folder == '04-tablet-7' ? 1000.0 : 178.0);
          pos.jumpTo((pos.pixels + top - goal).clamp(0.0, pos.maxScrollExtent));
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull);
        await t.runAsync(() async {
          final bound =
              key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final img = await bound.toImage(pixelRatio: dpr);
          final png = await img.toByteData(format: ui.ImageByteFormat.png);
          final file = '$root/$folder/$label-${w}x$h.png';
          debugPrint('$file ${img.width} x ${img.height}');
          File(file).parent.createSync(recursive: true);
          File(file).writeAsBytesSync(png!.buffer.asUint8List());
          img.dispose();
        });
      }
    }

    await take('01-home', [square, tablet, phone]);
    final ctx = t.element(find.byType(Home));
    void push(Widget page) =>
        Navigator.push(ctx, MaterialPageRoute(builder: (_) => page));
    Future<void> back() async {
      Navigator.pop(ctx);
      await t.pumpAndSettle();
    }

    push(EditOptions(options));
    await t.pumpAndSettle();
    await take('06-options', [outer, tablet, phone]);
    await back();
    PaintingBinding.instance.imageCache.maximumSizeBytes = 350 << 20;
    await t.runAsync(() async {
      await TourDetails.init(prefs);
      final extra = await HttpOverrides.runWithHttpOverrides(() async {
        final photos = await Future.wait(
          trip.stops.map((s) => TourDetails.photos(s.spot)),
        );
        final info = await TourDetails.info(trip.stops[1].spot);
        await TourDetails.info(trip.stops[2].spot);
        expect(info.hours, isNotEmpty);
        expect(info.partial, isFalse);
        return photos.expand((l) => l.take(3));
      }, _PreviewNetwork());
      final client = _PreviewNetwork().createHttpClient(null);
      debugNetworkImageHttpClientProvider = () => client;
      try {
        await Future.wait([
          for (final url in extra.map((e) => e.original))
            precacheImage(
              NetworkImage(
                url,
                webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
              ),
              ctx,
            ),
        ]);
      } finally {
        debugNetworkImageHttpClientProvider = null;
        client.close();
      }
    });

    push(TripPage(j, trip, archive: false, active: false));
    await t.pumpAndSettle();
    await take('02-course', [inner, tablet, phone]);
    await t.tap(find.textContaining('유류비 : ').first);
    await t.pumpAndSettle();
    expect(find.text('귀가'), findsOneWidget);
    await take('07-costs', [tablet, phone]);
    await t.tap(find.text('확인'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('코스 공유하기'));
    await t.pumpAndSettle();
    await take('08-share', [square, tablet, phone]);
    await back();
    Future<Finder> card(int i) async {
      final f = find.byKey(ValueKey(trip.stops[i].spot.id));
      await t.scrollUntilVisible(
        f,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(t.element(f), alignment: 0.27);
      await t.pumpAndSettle();
      return f;
    }

    final food = await card(1);
    await t.drag(food, const Offset(-260, 0));
    await t.pumpAndSettle();
    expect(
      find.descendant(of: food, matching: find.textContaining('2 / ')),
      findsOneWidget,
    );
    await take('03-food', [wide, tablet, phone], align: food);
    await t.tap(find.text(trip.stops[1].spot.name).first);
    await t.pumpAndSettle();
    expect(find.text('장소 상세'), findsOneWidget);
    await take('04-detail', [inner, tablet, phone]);
    await back();
    await back();
    final live = Trip(options.copy()..live = true)
      ..stops.addAll(trip.copy().stops.take(3))
      ..checked = 2;
    j.active = live;
    push(TripPage(j, live, archive: false, active: true));
    await t.pumpAndSettle();
    final beach = find.byKey(ValueKey(live.stops.last.spot.id));
    await take('05-arrival', [tablet, phone], align: beach);
    await back();
  }, timeout: const Timeout(Duration(minutes: 4)));
}
