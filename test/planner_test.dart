import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:nrgj/catalog.dart';
import 'package:nrgj/planner.dart';

void main() {
  loadCatalog();
  final p = Planner(Random(923));
  test('all city routes obey area, time, budget, travel and uniqueness', () {
    expect(cities.length, 32);
    expect(spots.length, 192);
    for (final city in cities.keys) {
      final o = Options()
        ..city = city
        ..target = city;
      for (int k = 0; k < 10; k++) {
        final result = p.draw(o, {})!;
        expect(result.stops.map((s) => s.spot.city).toSet(), {city});
        expect(
          result.stops.map((s) => s.spot.id).toSet().length,
          result.stops.length,
        );
        expect(result.total, lessThanOrEqualTo(o.budget));
        expect(result.finish, lessThanOrEqualTo(o.end));
        expect(result.stops.every((s) => s.ride <= o.limit), isTrue);
        expect(result.homeRide.time, lessThanOrEqualTo(o.limit));
      }
    }
  });
  test('optional nearby filter applies to both modes and rerolls', () {
    const key = '강릉/경포호';
    final o = Options()
      ..city = '강릉'
      ..target = key
      ..radius = 5;
    for (final live in [false, true]) {
      o.live = live;
      final result = p.draw(o, {key})!;
      final again = p.draw(o, {key}, previous: result)!;
      for (final t in [result, again]) {
        expect(t.copy().options.destination, '경포호 반경 5km');
        for (final s in t.stops) {
          expect(km(s.spot.point, spots[key]!.point), lessThanOrEqualTo(5));
          expect(s.spot.id, isNot(key));
        }
      }
      if (live) {
        expect(result.stops.length, 1);
        final next = p.next(result, {key})!;
        expect(km(next.spot.point, spots[key]!.point), lessThanOrEqualTo(5));
        expect(next.spot.id, isNot(result.stops.first.spot.id));
      }
    }
  });
  test('late arrival or depleted budget prevents the next draw', () {
    final o = Options()..live = true;
    final t = p.draw(o, {})!;
    expect(p.next(t, {}), isNotNull);
    t.stops.first.cost = o.budget + 1;
    expect(p.next(t, {}), isNull);
    t.stops.first
      ..cost = 0
      ..arrival = o.end;
    expect(p.next(t, {}), isNull);
  });
  test('island, exclusion, impossible times and transit', () {
    final o = Options()
      ..target = '제주'
      ..limit = 360;
    expect(p.draw(o, {}), isNull);
    o.city = '제주';
    expect(p.draw(o, spots.keys.toSet()), isNull);
    o.exclude = false;
    for (final vehicle in [0, 1, 2]) {
      o.vehicle = vehicle;
      expect(p.draw(o, spots.keys.toSet()), isNotNull);
    }
    o.end = o.start + 5;
    expect(p.draw(o, {}), isNull);
  });
}
