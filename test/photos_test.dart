import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nrgj/catalog.dart';
import 'package:nrgj/place_photo.dart';

void main() {
  setUpAll(() => loadCatalog(File('assets/tour.json').readAsStringSync()));

  test('TourAPI photos are linked to their stop in saved trips', () {
    final withPhotos = spots.values.where((s) => s.photo != null);
    expect(withPhotos.length, greaterThan(20000));
    expect(withPhotos.map((s) => s.type).toSet(), {0, 1, 2, 3, 4, 5});
    for (final s in withPhotos.take(100)) {
      final copy = Spot.fromRow(s.toRow());
      expect(copy.photo!.toRow(), s.photo!.toRow());
      expect(
        copy.photo!.original,
        startsWith('https://tong.visitkorea.or.kr/cms/'),
      );
      expect(
        copy.photo!.thumbnail,
        startsWith('https://tong.visitkorea.or.kr/cms/'),
      );
    }
    final missing = spots.values.firstWhere((s) => s.photo == null);
    expect(Spot.fromRow(missing.toRow()).photo, isNull);
    expect(
      TourPhoto.parse([3, '../bad', 'resource/10/10_image3_1.jpg']),
      isNull,
    );
    expect(
      TourPhoto.parse([
        2,
        'resource/10/10_image2_1.jpg',
        'resource/10/10_image3_1.jpg',
      ]),
      isNull,
    );
  });

  testWidgets('a failed download offers retry without hiding the address', (
    t,
  ) async {
    final spot = spots.values.firstWhere((s) => s.photo != null);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(children: [PlacePhoto(spot), Text(spot.address)]),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('사진 다시 불러오기'), findsOneWidget);
    await t.tap(find.text('사진 다시 불러오기'));
    await t.pumpAndSettle();
    expect(find.text('사진 다시 불러오기'), findsOneWidget);
    expect(find.text(spot.address), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
