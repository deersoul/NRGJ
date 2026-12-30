import 'package:flutter_test/flutter_test.dart';
import 'package:nrgj/catalog.dart';
import 'package:nrgj/tour_details.dart';

void main() {
  test('weekday and weekend hours are displayed on separate lines', () {
    final data = VisitInfo.parse({}, {
      'opentimefood': '[평일]- 06:00~20:30- 마지막 주문 20:00[주말]- 07:00~19:30',
    });
    expect(data.hours, '[평일] 06:00~20:30\n마지막 주문 20:00\n[주말] 07:00~19:30');
  });
  test(
    'photos keep cover order, verify source, license, content id and duplicates',
    () {
      final spot = Spot.fromRow([
        '1',
        '강릉',
        '예시',
        1,
        37.0,
        128.0,
        '테스트로 1',
        [3, 'resource/10/110_image2_1.jpg', 'resource/10/110_image3_1.jpg'],
      ]);
      const base = 'https://tong.visitkorea.or.kr/cms/resource/';
      final image = {
        'contentid': '1',
        'cpyrhtDivCd': 'Type1',
        'originimgurl': '${base}11/111_image2_1.jpg',
      };
      final list = gallery(spot, [
        {...image, 'originimgurl': spot.photo!.thumbnail},
        image,
        image,
        {
          ...image,
          'cpyrhtDivCd': 'Type2',
          'originimgurl': '${base}12/112_image2_1.jpg',
        },
        {
          ...image,
          'contentid': '2',
          'originimgurl': '${base}13/113_image2_1.jpg',
        },
        {
          ...image,
          'originimgurl':
              'https://example.com/cms/resource/14/114_image2_1.jpg',
        },
      ]);
      expect(list.map((p) => p.original), [
        spot.photo!.original,
        image['originimgurl'],
      ]);
      expect(list.last.license, 1);
    },
  );
  test(
    'hours and parking rules for food, culture, shopping and attractions',
    () {
      for (final item in [
        ('food', 'opentimefood'),
        ('culture', 'usetimeculture'),
        ('shopping', 'opentime'),
        ('', 'usetime'),
      ]) {
        final data = VisitInfo.parse(
          {'overview': '카페 &amp; 정원<br />테스트'},
          {
            item.$2: '- 11:00~20:00- 준비시간 14:00~15:00',
            'restdate${item.$1}': '월요일',
            'parking${item.$1}': '가능',
            'parkingfee': '무료',
          },
        );
        expect(data.description, '카페 & 정원\n테스트');
        expect(data.hours, '11:00~20:00\n준비시간 14:00~15:00');
        expect(data.closed, '월요일');
        expect(data.parking, contains('가능'));
        expect(data.parking, contains('무료'));
      }
      expect(VisitInfo.parse({}, {}).hours, isEmpty);
      expect(VisitInfo.parse({}, {}).closed, isEmpty);
    },
  );
}
