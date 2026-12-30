import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nrgj/catalog.dart';
import 'package:nrgj/course_link.dart';
import 'package:nrgj/main.dart';
import 'package:nrgj/planner.dart';
import 'package:nrgj/store.dart';
import 'package:nrgj/trip_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => loadCatalog(File('assets/tour.json').readAsStringSync()));
  final planner = Planner(Random(24));
  String token(Trip trip) =>
      CourseLink.tokenFrom(Uri.parse(CourseLink.url(trip)))!;
  test(
    'freeze itinerary, including return and costs, without private fields',
    () {
      for (final vehicle in [0, 1, 2]) {
        final options = Options()
          ..setDeparture(
            '서울',
            point: (lat: 37.535786, lon: 126.945678),
            label: '우리 집',
          )
          ..vehicle = vehicle
          ..target = '서울'
          ..budget = 199999;
        final sent = planner.draw(options, {})!;
        sent.stops.first.done = true;
        sent.checked = 1;
        sent.stops.first.cost += 333;
        final encoded = token(sent);
        final raw = utf8.decode(base64Url.decode(base64Url.normalize(encoded)));
        for (final field in [
          '37.535786',
          '126.945678',
          '우리 집',
          '199999',
          sent.id,
        ]) {
          expect(raw, isNot(contains(field)));
        }
        final received = CourseLink.decode(encoded)!.copy();
        expect(received.shared, isTrue);
        expect(received.options.departurePoint, isNull);
        expect(received.checked, 0);
        expect(received.signature, sent.signature);
        expect(received.total, sent.total);
        expect(received.finish, sent.finish);
        expect(received.homeRide, sent.homeRide);
        expect(received.roundTripFare, sent.roundTripFare);
        expect(token(received), encoded);
      }
    },
  );
  test('a live draw shares only the places already drawn', () {
    final sent = planner.draw(Options()..live = true, {})!;
    final before = token(sent);
    sent.stops.add(planner.next(sent, {})!);
    expect(CourseLink.decode(before)!.stops.length, 1);
    expect(CourseLink.decode(token(sent))!.stops.length, 2);
  });
  test('reject truncated, invalid, missing or duplicate stops', () {
    expect(CourseLink.tokenFrom(Uri.parse(appUrl)), isNull);
    expect(CourseLink.tokenFrom(Uri.parse('$appUrl/share')), isNull);
    final encoded = token(planner.draw(Options(), {})!);
    final data = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(encoded))),
    );
    String pack() =>
        base64Url.encode(utf8.encode(jsonEncode(data))).replaceAll('=', '');
    for (final bad in [
      '',
      '%20',
      'AAAA',
      'a' * 4097,
      encoded.substring(0, encoded.length - 3),
    ]) {
      expect(CourseLink.decode(bad), isNull);
    }
    data[7].add(data[7].last);
    expect(CourseLink.decode(pack()), isNull);
    data[7].removeLast();
    data[7][0][0] = 'missing';
    expect(CourseLink.decode(pack()), isNull);
  });
  testWidgets('send a generated link and open in a separate journal', (
    t,
  ) async {
    loadCatalog();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final sender = Journal(prefs, planner);
    final sent = planner.draw(Options(), {})!;
    await t.pumpWidget(
      MaterialApp(home: TripPage(sender, sent, archive: false, active: false)),
    );
    await t.tap(find.byTooltip('코스 공유하기'));
    await t.pumpAndSettle();
    expect(find.text('여행 코스 공유하기'), findsOneWidget);
    final link = t.widget<SelectableText>(find.byType(SelectableText)).data!;
    expect(link, CourseLink.url(sent));
    final journal = Journal(prefs, planner)
      ..active = planner.draw(Options(), {});
    final existing = journal.active;
    await t.pumpWidget(TravelApp(journal, launchUri: Uri.parse(link)));
    await t.pumpAndSettle();
    expect(find.text(sent.stops.first.spot.name), findsOneWidget);
    expect(find.text('조건 변경'), findsNothing);
    expect(journal.needsOrigin, isTrue);
    await t.tap(find.text('보관함에 저장'));
    await t.pumpAndSettle();
    expect(journal.active, same(existing));
    expect(CourseLink.url(Journal(prefs, planner).saved.single), link);
    await t.pumpWidget(
      TravelApp(
        journal,
        key: UniqueKey(),
        launchUri: Uri.parse('$appUrl/course/broken'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('코스를 열 수 없어요'), findsOneWidget);
  });
}
