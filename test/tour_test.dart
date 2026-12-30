import 'dart:convert';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:nrgj/catalog.dart';
import 'package:nrgj/planner.dart';

void main() {
  const sample = [
    ['301', '강릉', '테스트 식당', 1, 37.78, 128.91, '강원특별자치도 강릉시 테스트로 1 2층'],
    ['302', '강릉', '테스트 커피', 2, 37.79, 128.90, '강원특별자치도 강릉시 테스트로 2'],
    ['303', '강릉', '테스트 공원', 0, 37.79, 128.91, '강원특별자치도 강릉시 테스트로 3'],
    ['304', '강릉', '테스트 전시관', 3, 37.78, 128.90, '강원특별자치도 강릉시 테스트로 4'],
    ['305', '평창', '테스트 커피', 2, 37.36, 128.39, '강원특별자치도 평창군 테스트로 5'],
  ];
  test('fallback records have addresses and keep their original ids', () {
    loadCatalog();
    expect(spots.length, 192);
    expect(
      spots.values.every(
        (s) => s.address.contains(s.city) && s.address.contains(' '),
      ),
      isTrue,
    );
    expect(spots['수원/화성행궁']!.address, contains('정조로'));
  });
  test(
    'a full TourAPI catalog replaces generic stops and preserves old trips',
    () {
      loadCatalog();
      final planner = Planner(Random(9));
      final oldTrip = planner.draw(Options(), {})!;
      loadCatalog(jsonEncode(sample));
      expect(oldTrip.copy().signature, oldTrip.signature);
      expect(spots.length, 5);
      expect(cities['평창'], isNotNull);
      final o = Options()
        ..city = '강릉'
        ..target = 'tour/303'
        ..radius = 5;
      final t = planner.draw(o, {})!;
      expect(t.stops.map((s) => s.spot.type), containsAll([1, 2]));
      expect(
        t.stops.every((s) => s.spot.city == '강릉' && s.spot.tourId != null),
        isTrue,
      );
      expect(spots['tour/301']!.query, '강릉 테스트 식당');
      expect(spots['tour/301']!.address, endsWith('2층'));
      expect(spots['tour/301']!.searchText, contains('테스트로1'));
      o.live = true;
      final live = planner.draw(o, {})!;
      expect(live.stops.length, 1);
      final second = planner.next(live, {})!;
      expect(second.spot.id, isNot(live.stops.first.spot.id));
      expect(second.spot.city, '강릉');
      loadCatalog();
      expect(t.copy().signature, t.signature);
    },
  );
}
