import 'dart:convert';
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

const online = bool.fromEnvironment('TOUR_PHOTO_PREVIEW');

class _PreviewNetwork extends HttpOverrides {}

void main() {
  testWidgets('draw, save, start, check in and resume a live trip', (t) async {
    final catalog = File('assets/tour.json').readAsStringSync();
    if (online) {
      loadCatalog(catalog);
    } else {
      // Exercise the old catalog format and the entire photo-free trip flow.
      final data = jsonDecode(catalog);
      for (final row in data['places']) {
        row.length = 7;
      }
      loadCatalog(jsonEncode(data));
    }
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final j = Journal(prefs, Planner(Random(24)));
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
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(780, 1688);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: TravelApp(j)));
    await t.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/coast.png'),
        key.currentContext!,
      );
    });
    await t.pumpAndSettle();
    final gallery = ui.PictureRecorder();
    final canvas = Canvas(gallery);
    canvas.drawColor(const Color(0xffe4f1f0), BlendMode.src);
    Future<void> photo(String name) async {
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.runAsync(() async {
        final bound =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final shot = await bound.toImage(pixelRatio: 2);
        final bytes = await shot.toByteData(format: ui.ImageByteFormat.png);
        File('preview/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        final index =
            (online
                    ? ['gallery', 'details', 'hours']
                    : ['origin', 'county', 'next'])
                .indexOf(name);
        if (index >= 0) {
          final bounds = Rect.fromLTWH(26 + index * 412.0, 26, 390, 844);
          final clip = RRect.fromRectAndRadius(
            bounds,
            const Radius.circular(24),
          );
          canvas.drawShadow(
            Path()..addRRect(clip),
            const Color(0x44002421),
            7,
            false,
          );
          canvas.save();
          canvas.clipRRect(clip);
          canvas.drawImageRect(
            shot,
            const Rect.fromLTWH(0, 0, 780, 1688),
            bounds,
            Paint()..filterQuality = FilterQuality.medium,
          );
          canvas.restore();
          if (index == 2) {
            final result = await gallery.endRecording().toImage(1266, 896);
            final output = await result.toByteData(
              format: ui.ImageByteFormat.png,
            );
            File(
              online ? 'preview/visit.png' : 'preview/overview.png',
            ).writeAsBytesSync(output!.buffer.asUint8List());
            result.dispose();
          }
        }
        shot.dispose();
      });
    }

    Future<void> tap(String s) async {
      await t.tap(find.text(s).first);
      await t.pumpAndSettle();
    }

    if (online) {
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
      final ctx = t.element(find.byType(Home));
      await t.runAsync(() async {
        await TourDetails.init(prefs);
        final extra = await HttpOverrides.runWithHttpOverrides(() async {
          final photos = await Future.wait(
            trip.stops.map((s) => TourDetails.photos(s.spot)),
          );
          final info = await TourDetails.info(trip.stops[1].spot);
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
      if (!ctx.mounted) return;
      Navigator.push(
        ctx,
        MaterialPageRoute(
          builder: (_) => TripPage(j, trip, archive: false, active: false),
        ),
      );
      await t.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        final card = find.byKey(ValueKey(trip.stops[i].spot.id));
        await t.scrollUntilVisible(
          card,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await Scrollable.ensureVisible(t.element(card), alignment: 0.27);
        await t.pumpAndSettle();
        expect(
          find.descendant(
            of: card,
            matching: find.byIcon(Icons.open_in_full_rounded),
          ),
          findsOneWidget,
        );
        await photo('stop${i + 1}');
        if (i == 1) {
          await t.drag(card, const Offset(-260, 0));
          await t.pumpAndSettle();
          expect(
            find.descendant(of: card, matching: find.textContaining('2 / ')),
            findsOneWidget,
          );
          await photo('gallery');
          await tap(trip.stops[i].spot.name);
          await photo('details');
          await t.scrollUntilVisible(
            find.text('주차 정보'),
            220,
            scrollable: find.byType(Scrollable).first,
          );
          await t.pumpAndSettle();
          await photo('hours');
          expect(find.text('휴무일'), findsOneWidget);
          await t.tap(find.byType(BackButton));
          await t.pumpAndSettle();
        }
        if (i == 0) {
          await t.tap(card);
          await t.pumpAndSettle();
          expect(find.byType(InteractiveViewer), findsOneWidget);
          await photo('photo_viewer');
          await t.tap(find.byTooltip('사진 닫기'));
          await t.pumpAndSettle();
        }
      }
      return;
    }
    await photo('home');
    expect(find.byIcon(Icons.share_outlined), findsNothing);
    await tap('대중교통');
    expect(Journal(prefs, Planner()).options.vehicle, 1);
    await tap('오늘의 여행 뽑기');
    await t.tap(find.byTooltip('코스 공유하기'));
    await t.pumpAndSettle();
    expect(
      t.widget<SelectableText>(find.byType(SelectableText)).data,
      startsWith('https://deersoul6662.xyz/NRGJ/course/'),
    );
    await photo('share');
    await t.tapAt(const Offset(6, 6));
    await t.pumpAndSettle();
    final fare = find.textContaining('대중교통비 : ').first;
    expect(fare, findsOneWidget);
    await t.tap(fare);
    await t.pumpAndSettle();
    expect(find.text('귀가'), findsOneWidget);
    await tap('확인');
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await tap('자차');
    expect(j.options.vehicle, 0);
    await tap('조건 변경');
    await photo('settings');
    await tap('서울');
    await tap('전남');
    await photo('origin');
    await t.enterText(find.byType(TextField), '해남');
    await t.pumpAndSettle();
    await tap('해남군');
    await tap('전남 해남군');
    await t.enterText(find.byType(TextField), '진천');
    await t.pumpAndSettle();
    await photo('county');
    await tap('진천군');
    await tap('조건 적용하기');
    expect(j.options.city, '진천');
    await tap('조건 변경');
    await tap('어디든 좋아요');
    await t.enterText(find.byType(TextField), '진천군');
    await t.pumpAndSettle();
    await tap('진천');
    await photo('destination');
    await t.enterText(find.byType(TextField), '경포호');
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ListTile, '경포호수광장'));
    await t.pumpAndSettle();
    await photo('nearby');
    expect(find.text('경포호수광장 반경 5km'), findsOneWidget);
    await tap('목적지 적용');
    expect(find.text('경포호수광장 반경 5km'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await tap('조건 변경');
    await tap('어디든 좋아요');
    await t.enterText(find.byType(TextField), '진천군');
    await t.pumpAndSettle();
    await tap('진천');
    await tap('목적지 적용');
    await tap('조건 적용하기');
    expect(j.options.target, '진천');
    await tap('오늘의 여행 뽑기');
    await photo('course');
    expect(find.textContaining('유류비 : '), findsWidgets);
    expect(find.byTooltip('주소 복사'), findsWidgets);
    await t.tap(find.byTooltip('코스 저장'));
    await t.pumpAndSettle();
    expect(j.saved.length, 1);
    await tap('다시 뽑기');
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await tap('도착할 때마다');
    await tap('오늘의 여행 뽑기');
    await photo('live');
    expect(j.active!.checked, 0);
    final first = t.widget<TripPage>(find.byType(TripPage)).initial.stops.first;
    expect(Journal(prefs, Planner()).active!.signature, first.spot.id);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await tap('첫 장소 이어가기');
    expect(find.text(first.spot.name), findsOneWidget);
    await tap('시간·비용 수정');
    await photo('arrival');
    expect(find.text(first.spot.address), findsWidgets);
    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
    expect(j.active!.checked, 0);
    await tap('도착 완료 · 다음 장소 뽑기');
    expect(j.active!.checked, 1);
    expect(j.active!.stops.first.arrival, first.arrival);
    expect(j.active!.stops.first.cost, first.cost);
    expect(j.active!.stops.last.spot.id, isNot(first.spot.id));
    await t.pump(const Duration(seconds: 5));
    await photo('next');
    final restored = Journal(prefs, Planner());
    expect(restored.active!.checked, 1);
    expect(restored.active!.stops.length, 2);
    await tap('종료');
    await tap('여행 종료');
    expect(j.history.single.stops.length, 1);
    await tap('홈');
    await t.pumpAndSettle();
    t.view.physicalSize = const Size(640, 1136);
    await t.pumpAndSettle();
    await photo('small');
  });
}
