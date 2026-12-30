import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nrgj/store.dart';
import 'package:nrgj/city_lookup.dart';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:nrgj/catalog.dart';
import 'package:nrgj/planner.dart';

void main() {
  final planner = Planner(Random(101));
  setUpAll(() => loadCatalog(File('assets/tour.json').readAsStringSync()));
  test(
    'offline GPS lookup handles cities, counties, islands and non-Korean fixes',
    () {
      final polygons =
          jsonDecode(File('assets/cities.json').readAsStringSync()) as List;
      expect(polygons.map((p) => p[0]).toSet(), cities.keys.toSet());
      for (final example in [
        ('서울', 37.5665, 126.9780),
        ('세종', 36.4801, 127.2890),
        ('수원', 37.2636, 127.0286),
        ('해남', 34.5733, 126.5992),
        ('진천', 36.8554, 127.4356),
        ('제주', 33.4996, 126.5312),
        (null, 0.0, 0.0),
      ]) {
        expect(
          cityInBoundaries((lat: example.$2, lon: example.$3), polygons),
          example.$1,
        );
      }
    },
  );
  test('first fix, fallback, explicit pick and relaunch precedence', () async {
    for (final city in ['진천', null, 'error']) {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final journal = Journal(prefs, planner);
      await journal.initializeOrigin(() async {
        if (city == 'error') throw StateError('denied');
        return city;
      });
      expect(journal.options.startLabel, city == '진천' ? '진천' : '서울');
      expect(journal.options.departurePoint, isNull);
      journal.options.setDeparture('해남', point: cities['해남'], label: '전남 해남군');
      await journal.persist();
      final restored = Journal(prefs, planner);
      var calls = 0;
      await restored.initializeOrigin(() async {
        calls++;
        return '수원';
      });
      expect(calls, 0);
      expect(restored.options.startLabel, '전남 해남군');
      expect(restored.options.origin, cities['해남']);
    }
    SharedPreferences.setMockInitialValues({});
    final j = Journal(await SharedPreferences.getInstance(), planner);
    final fix = Completer<String?>();
    final init = j.initializeOrigin(() => fix.future);
    j.needsOrigin = false;
    j.options.setDeparture('해남');
    fix.complete('진천');
    await init;
    expect(j.options.city, '해남');
  });
  test('county, town and road searches return local addresses first', () {
    for (final query in ['전라남도 해남군', '해남읍', '충청북도 진천군', '진천읍', '석장2길 23']) {
      final city = query.contains('해남') ? '해남' : '진천';
      expect(searchSpots(compactSearch(query)).first.city, city, reason: query);
    }
    expect(searchSpots('진천').take(10).every((s) => s.city == '진천'), isTrue);
  });
  test(
    'nationwide import has unique places, contact addresses and county coverage',
    () {
      expect(hasTourData, isTrue);
      expect(spots.length, greaterThan(30000));
      expect(departures.length, greaterThan(250));
      expect(departures.map((d) => d.region).toSet(), regions.toSet());
      expect(departures.map((d) => d.city).toSet(), cities.keys.toSet());
      expect(departures.where((a) => a.district == '고성군').length, 2);
      expect(
        spots.values.every(
          (s) =>
              s.tourId != null &&
              s.address.trim().isNotEmpty &&
              s.name.trim().isNotEmpty,
        ),
        isTrue,
      );
      expect(
        spots.values.map((s) => (s.name, s.address)).toSet().length,
        spots.length,
      );
      for (final city in ['해남', '진천']) {
        expect(
          inCity(city).map((s) => s.type).toSet(),
          containsAll([0, 1, 2, 3]),
        );
      }
    },
  );
  test(
    'all district origins have a viable itinerary within their own city or county',
    () {
      for (final d in departures) {
        final o = Options()
          ..setDeparture(
            d.city,
            point: d.point,
            label: '${d.region} ${d.district}',
          )
          ..target = d.city;
        final result = planner.draw(o, {});
        expect(result, isNotNull, reason: d.district);
        expect(result!.finish, lessThanOrEqualTo(o.end));
        expect(result.total, lessThanOrEqualTo(o.budget));
        expect(result.copy().options.origin, d.point);
        expect(result.stops.every((s) => s.spot.city == d.city), isTrue);
      }
    },
  );
  test(
    'GPS and venue origins persist, use their own coordinates, and clear on area selection',
    () {
      final d = departures.firstWhere((a) => a.district == '진천군');
      final start = inCity(d.city).firstWhere((s) => s.type == 2);
      final o = Options()
        ..setDeparture(d.city, point: start.point, label: 'GPS 위치')
        ..live = true;
      expect(o.copy().origin, start.point);
      o.setDeparture(
        d.city,
        point: start.point,
        label: start.name,
        spotId: start.id,
      );
      final trip = planner.draw(o, {})!;
      expect(trip.stops.first.spot.id, isNot(start.id));
      expect(trip.homeRide, o.travel(trip.stops.first.spot.point, start.point));
      o.setDeparture('해남');
      expect(o.copy().origin, cities['해남']);
      expect(o.departureId, isNull);
    },
  );
}
