import 'dart:math';
import 'dart:convert';
import 'catalog.dart';

String clock(int m) =>
    '${(m ~/ 60).toString().padLeft(2, "0")}:${(m % 60).toString().padLeft(2, "0")}';
String won(int n) =>
    '${n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}원';
String duration(int m) =>
    m < 60 ? '$m분' : '${m ~/ 60}시간${m % 60 == 0 ? "" : " ${m % 60}분"}';
double km(Point a, Point b) {
  final x = (a.lon - b.lon) * 111 * cos((a.lat + b.lat) * pi / 360),
      y = (a.lat - b.lat) * 111;
  return sqrt(x * x + y * y);
}

const vehicles = ['자차', '대중교통', '도보'];
const fuelPerKm = 230;
const baseFare = 1600;
const extraFare = 120;
const walkThreshold = 0.85;
const expenseNames = ['현장 비용', '식비', '카페 비용', '관람비', '현장 비용', '쇼핑비'];
const modes = ['한 번에 뽑기', '도착할 때마다'];
const missions = [
  '이곳을 세 글자로 표현해 보세요.',
  '주변에서 주황색 물건 세 개 찾기!',
  '오늘의 풍경을 5초 영상으로 남겨 보세요.',
  '간판에서 내 이름에 있는 글자 찾기!',
  '지금 이 순간과 어울리는 노래 한 곡 고르기.',
  '발끝과 풍경이 함께 나오도록 사진 찍기!',
  '다음 간식은 가위바위보로 정해 보세요.',
  '주변에서 동그라미 모양 다섯 개 찾기!',
];

class Options {
  String city = '서울';
  Point? departurePoint;
  String? departureName;
  String? departureId;
  String get startLabel => departureName == 'GPS 위치' && departureId == null
      ? '$city (GPS)'
      : departureName ?? city;
  void setDeparture(
    String area, {
    Point? point,
    String? label,
    String? spotId,
  }) {
    city = area;
    departurePoint = point;
    departureName = label;
    departureId = spotId;
  }

  String? target;
  int radius = 0;
  String get destination {
    final key = target;
    if (key == null) return '어디든 좋아요';
    if (radius == 0) return '$key 안에서';
    return '${findSpot(key)?.name ?? key} 반경 ${radius}km';
  }

  bool allows(Spot s) {
    final key = target;
    if (key == null) return true;
    if (radius == 0) return s.city == key;
    final center = findSpot(key)?.point ?? cities[key];
    if (center == null) return false;
    return km(s.point, center) <= radius;
  }

  int people = 2,
      budget = 100000,
      vehicle = 0,
      limit = 90,
      start = 600,
      end = 1200;
  bool live = false, exclude = true;
  Set<int> likes = {0, 1, 2};
  Options();
  Options.from(Map j) {
    target = j['target'];
    radius = j['radius'] ?? 0;
    city = j['city'];
    if (j['departure'] != null) {
      final point = j['departure'];
      departurePoint = (
        lat: (point[0] as num).toDouble(),
        lon: (point[1] as num).toDouble(),
      );
      departureName = j['departureName'];
      departureId = j['departureId'];
    }
    if (!cities.containsKey(city)) city = '서울';
    if (target != null &&
        findSpot(target!) == null &&
        !cities.containsKey(target)) {
      target = null;
    }
    people = j['people'];
    budget = j['budget'];
    vehicle = j['vehicle'];
    limit = j['limit'];
    start = j['start'];
    end = j['end'];
    live = j['live'];
    exclude = j['exclude'];
    likes = Set<int>.from(j['likes']);
  }
  Map<String, dynamic> toJson() => {
    'city': city,
    if (departurePoint != null) ...{
      'departure': [departurePoint!.lat, departurePoint!.lon],
      'departureName': departureName,
      'departureId': departureId,
    },
    'target': target,
    'radius': radius,
    'people': people,
    'budget': budget,
    'vehicle': vehicle,
    'limit': limit,
    'start': start,
    'end': end,
    'live': live,
    'exclude': exclude,
    'likes': likes.toList(),
  };
  Options copy() => Options.from(toJson());
  Point get origin => departurePoint ?? cities[city]!;
  String get mode => modes[live ? 1 : 0];
  String get budgetLabel =>
      budget % 10000 == 0 ? '${budget ~/ 10000}만 원' : won(budget);
  String get fareName => switch (vehicle) {
    0 => '유류비',
    1 => '대중교통비',
    _ => '교통비',
  };
  String get fareHint => switch (vehicle) {
    0 => '차량 1대 기준 · 예상 거리 1km당 유류비 ${won(fuelPerKm)}',
    1 => '일행 $people명 기준 · 1인당 구간 기본요금 ${won(baseFare)}',
    _ => '전 구간을 걸어서 이동해요. 교통비는 0원이에요.',
  };
  String get fareRule => switch (vehicle) {
    0 =>
      '차량 1대의 예상 주행거리 1km당 ${won(fuelPerKm)}을 적용하고 구간마다 100원 단위로 올려요. 실제 연비와 유가에 따라 달라져요.',
    1 =>
      '구간마다 1인당 10km까지 ${won(baseFare)}, 이후 1km당 ${won(extraFare)}을 더해요. ${(walkThreshold * 1000).round()}m 미만은 걸어가요. 실제 노선과 환승 할인은 반영하지 않아요.',
    _ => fareHint,
  };
  String legName(int fare) =>
      vehicle == 1 && fare == 0 ? '도보' : vehicles[vehicle];
  String fareLabel(int amount) => '$fareName : ${won(amount)}';

  // Road distance is an approximation. Include access/parking time per leg.
  ({int time, int cost}) travel(Point from, Point to) {
    final d = km(from, to) * 1.38;
    return switch (vehicle) {
      0 => (
        time: ((8 + min(12, d) * 2 + max(0, d - 12) * 1.1) / 5).ceil() * 5,
        cost: (d * fuelPerKm / 100).ceil() * 100,
      ),
      1 =>
        d < walkThreshold
            ? (time: max(5, (d * 15).ceil()), cost: 0)
            : (
                time: ((14 + d * 2.2) / 5).ceil() * 5,
                cost: (baseFare + max(0, d - 10).ceil() * extraFare) * people,
              ),
      _ => (time: max(5, (d * 15).ceil()), cost: 0),
    };
  }
}

class Stop {
  final Spot spot;
  int arrival, cost, ride, mission;
  // Preserve the actual leg estimate, including legs starting at a GPS check-in.
  int fare;
  int get placeCost => cost - fare;
  bool estimatedSplit = false;
  bool done = false;
  Stop(this.spot, this.arrival, this.cost, this.ride, this.mission, this.fare);
  int? sharedVisitMinutes;
  int get visitMinutes => sharedVisitMinutes ?? dwell[spot.type];
  int get leave => arrival + visitMinutes;
  Stop.from(Map j)
    : spot = findSpot(j['id']) ?? Spot.fromRow(j['place']),
      arrival = j['at'],
      cost = j['cost'],
      fare = j['fare'] ?? 0,
      estimatedSplit = j['estimatedSplit'] ?? false,
      sharedVisitMinutes = j['visitMinutes'],
      ride = j['ride'],
      mission = j['mission'],
      done = j['done'];
  Map<String, dynamic> toJson() => {
    'id': spot.id,
    if (spot.tourId != null) 'place': spot.toRow(),
    'at': arrival,
    'cost': cost,
    'fare': fare,
    if (estimatedSplit) 'estimatedSplit': true,
    if (sharedVisitMinutes != null) 'visitMinutes': sharedVisitMinutes,
    'ride': ride,
    'mission': mission,
    'done': done,
  };
}

class Trip {
  final Options options;
  final List<Stop> stops;
  final String id;
  // A shared snapshot has no precise origin. Use the sender's return leg.
  final ({int time, int cost})? _sharedReturn;
  bool get shared => _sharedReturn != null;
  Trip.snapshot(
    Options o,
    this.stops,
    String token,
    ({int time, int cost}) home,
  ) : options = o,
      id = 'course:$token',
      _sharedReturn = home;
  int checked = 0;
  String date = '';
  Trip(Options o)
    : _sharedReturn = null,
      options = o.copy(),
      stops = [],
      id = DateTime.now().microsecondsSinceEpoch.toString();
  Trip.from(Map j)
    : _sharedReturn = j['sharedReturn'] == null
          ? null
          : (
              time: j['sharedReturn'][0] as int,
              cost: j['sharedReturn'][1] as int,
            ),
      options = Options.from(j['options']),
      id = j['id'],
      date = j['date'],
      checked = j['checked'],
      stops = [for (final s in j['stops']) Stop.from(s)] {
    // Older journals stored only a combined amount. Keep that amount intact.
    for (var i = 0; i < stops.length; i++) {
      if (j['stops'][i]['fare'] != null) continue;
      final stop = stops[i];
      if (i < checked) {
        final from = i == 0 ? options.origin : stops[i - 1].spot.point;
        stop.fare = min(stop.cost, options.travel(from, stop.spot.point).cost);
        stop.estimatedSplit = options.vehicle != 2;
      } else {
        stop.fare = max(
          0,
          stop.cost - allowance[stop.spot.type] * options.people,
        );
      }
    }
  }
  Map<String, dynamic> toJson() => {
    if (_sharedReturn != null)
      'sharedReturn': [_sharedReturn.time, _sharedReturn.cost],
    'options': options,
    'id': id,
    'date': date,
    'checked': checked,
    'stops': stops,
  };
  Trip copy() => Trip.from(jsonDecode(jsonEncode(this)));
  int get spent => stops.fold(0, (n, s) => n + s.cost);
  ({int time, int cost}) get homeRide =>
      _sharedReturn ?? options.travel(stops.last.spot.point, options.origin);
  int get total => spent + homeRide.cost;
  int get roundTripFare => stops.fold(homeRide.cost, (n, s) => n + s.fare);
  int get placeTotal => stops.fold(0, (n, s) => n + s.placeCost);
  int get finish => stops.last.leave + homeRide.time;
  String get area => stops.map((s) => s.spot.city).toSet().join(' · ');
  String get signature => stops.map((s) => s.spot.id).join('|');
  Iterable<String> get visited => stops.take(checked).map((s) => s.spot.id);
}

class Planner {
  final Random random;
  Planner([Random? rng]) : random = rng ?? Random();
  // Live mode calls next exactly once per check-in. Future stops do not exist yet.
  Stop? next(Trip trip, Set<String> visited, {String? skip, Point? current}) {
    final o = trip.options, list = trip.stops;
    final at = list.isEmpty ? o.start : list.last.leave;
    final from = current ?? (list.isEmpty ? o.origin : list.last.spot.point);
    final used = list.map((s) => s.spot.id).toSet();
    final kinds = list.map((s) => s.spot.type).toSet();
    final origin = o.origin;
    final island = cityRegions[o.city] == '제주';
    final maxKm = switch (o.vehicle) {
      0 => o.limit / 1.5,
      1 => o.limit / 3.0,
      _ => o.limit / 20,
    };
    final candidates = o.target != null && o.radius == 0
        ? inCity(o.target!)
        : spots.values;
    final remaining = o.budget - trip.spent;
    if (at + 40 > o.end || remaining < 0) return null;
    Stop? best;
    double high = double.negativeInfinity;
    for (final s in candidates) {
      if ((s.point.lat - origin.lat).abs() * 111 > maxKm ||
          (s.point.lon - origin.lon).abs() * 85 > maxKm ||
          !o.allows(s) ||
          (cityRegions[s.city] == '제주') != island ||
          (o.city == '울릉') != (s.city == '울릉') ||
          s.id == o.departureId ||
          used.contains(s.id) ||
          s.id == skip ||
          (o.exclude && visited.contains(s.id))) {
        continue;
      }
      final leg = o.travel(from, s.point), back = o.travel(s.point, origin);
      if (leg.time > o.limit || back.time > o.limit) continue;
      final t = at + leg.time, cost = leg.cost + allowance[s.type] * o.people;
      if (t + dwell[s.type] + back.time > o.end ||
          cost + back.cost > remaining) {
        continue;
      }
      if (s.type == 3 && (t < 540 || t > 990)) continue;
      final meal = (t >= 690 && t <= 840) || (t >= 1050 && t <= 1200);
      if (s.type == 1 &&
          list.any((stop) => stop.spot.type == 1 && t - stop.arrival < 180)) {
        continue;
      }
      final score =
          random.nextDouble() * 6 +
          (o.likes.contains(s.type) ? 3 : 0) -
          (kinds.contains(s.type) ? 5 : 0) +
          (s.type == 1 ? (meal ? 4 : -2) : 0) +
          (list.isNotEmpty && list.last.spot.city == s.city ? 2 : 0) -
          leg.time / (list.isEmpty ? 42 : 11);
      final mission = random.nextInt(missions.length);
      if (score > high) {
        high = score;
        best = Stop(s, t, cost, leg.time, mission, leg.cost);
      }
    }
    return best;
  }

  Trip? draw(Options o, Set<String> visited, {Trip? previous}) {
    Trip? best;
    for (int n = 0; n < 12; n++) {
      final tr = Trip(o);
      while (tr.stops.length < (o.live ? 1 : 4)) {
        final s = next(
          tr,
          visited,
          skip: tr.stops.isEmpty && n < 8
              ? previous?.stops.first.spot.id
              : null,
        );
        if (s == null) break;
        tr.stops.add(s);
      }
      if (tr.stops.isEmpty && previous == null) break;
      if (tr.stops.isEmpty && previous != null && n < 8) n = 7;
      if (tr.stops.isEmpty || tr.signature == previous?.signature) continue;
      if (best == null || best.stops.length < tr.stops.length) best = tr;
      if (o.live || tr.stops.length >= 4) break;
    }
    return best;
  }
}
