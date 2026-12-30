import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nrgj/catalog.dart';
import 'package:nrgj/place_phone.dart';
import 'package:nrgj/tour_details.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('extract full Korean numbers, preserving separate contacts', () {
    expect(phoneNumbers('문의 02-123-4567 / 031)1234-5678 내선 20'), [
      '021234567',
      '03112345678',
    ]);
    expect(phoneNumbers('0507-1234-5678, 1588-1234, 15881234'), [
      '050712345678',
      '15881234',
    ]);
    expect(phoneNumbers('+82 (0)2 1234 5678'), ['+82212345678']);
    expect(phoneNumbers('휴무, 09:00~17:00, *123#, 2026-12-30'), isEmpty);
    expect(phoneNumbers('010-1234-5678#'), isEmpty);
  });
  testWidgets('tap passes only the chosen number to the dialer', (t) async {
    final calls = <Uri>[];
    Future<bool> dial(Uri target) async {
      calls.add(target);
      return true;
    }

    Future<void> show(String contact) => t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlacePhone(contact, dial: dial)),
      ),
    );
    await show('홈페이지 참고');
    expect(find.text('전화 걸기'), findsNothing);
    await show('예약 02-1234-5678');
    expect(calls, isEmpty);
    await t.tap(find.text('전화 걸기'));
    await t.pumpAndSettle();
    expect(calls.single.toString(), 'tel:0212345678');
    await show('대표 031-234-5678 / 예약 042-333-4444');
    await t.tap(find.text('전화 걸기'));
    await t.pumpAndSettle();
    expect(calls.length, 1);
    await t.tap(find.text('0423334444'));
    await t.pumpAndSettle();
    expect(calls.last.toString(), 'tel:0423334444');
  });
  testWidgets('device without a dialer keeps number available for copying', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlacePhone('1588-1234', dial: (_) async => false)),
      ),
    );
    await t.tap(find.text('전화 걸기'));
    await t.pumpAndSettle();
    expect(find.text('전화 앱을 열 수 없어요'), findsOneWidget);
    expect(find.text('15881234'), findsOneWidget);
  });
  testWidgets('course card reuses TourAPI intro with a phone field', (t) async {
    SharedPreferences.setMockInitialValues({
      'tour.details.v1': jsonEncode({
        '123/intro': [
          DateTime.now().millisecondsSinceEpoch,
          [
            {'contentid': '123', 'infocenterfood': '02-1234-5678'},
          ],
        ],
      }),
    });
    await TourDetails.init(await SharedPreferences.getInstance());
    final spot = Spot(
      '서울',
      '테스트',
      1,
      (lat: 37.5, lon: 127.0),
      '서울',
      tourId: '123',
    );
    await t.pumpWidget(MaterialApp(home: Scaffold(body: CardPhone(spot))));
    await t.pumpAndSettle();
    expect(find.text('02-1234-5678'), findsOneWidget);
    expect(find.text('전화 걸기'), findsOneWidget);
  });
}
