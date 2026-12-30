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

String nearest(Point p) =>
    cities.keys.reduce((a, b) => km(cities[a]!, p) < km(cities[b]!, p) ? a : b);
const vehicles = ['자동차', '대중교통', '도보'];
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
  String city = '수원';
  Point? departurePoint;
  String? departureName;
  String? departureId;
  String get startLabel => departureName ?? city;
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
    if (!cities.containsKey(city)) city = '수원';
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
  // Road distance is an approximation. Include access/parking time per leg.
  ({int time, int cost}) travel(Point from, Point to) {
    final d = km(from, to) * 1.38;
    return switch (vehicle) {
      0 => (
        time: ((8 + min(12, d) * 2 + max(0, d - 12) * 1.1) / 5).ceil() * 5,
        cost: (d * 2.3).ceil() * 100,
      ),
      1 =>
        d < 0.85
            ? (time: max(5, (d * 15).ceil()), cost: 0)
            : (
                time: ((14 + d * 2.2) / 5).ceil() * 5,
                cost: (1600 + max(0, d - 10).ceil() * 120) * people,
              ),
      _ => (time: max(5, (d * 15).ceil()), cost: 0),
    };
  }
}

class Stop {
  final Spot spot;
  int arrival, cost, ride, mission;
  bool done = false;
  Stop(this.spot, this.arrival, this.cost, this.ride, this.mission);
  int get leave => arrival + dwell[spot.type];
  Stop.from(Map j)
    : spot = findSpot(j['id']) ?? Spot.fromRow(j['place']),
      arrival = j['at'],
      cost = j['cost'],
      ride = j['ride'],
      mission = j['mission'],
      done = j['done'];
  Map<String, dynamic> toJson() => {
    'id': spot.id,
    if (spot.tourId != null) 'place': spot.toRow(),
    'at': arrival,
    'cost': cost,
    'ride': ride,
    'mission': mission,
    'done': done,
  };
}

class Trip {
  final Options options;
  final List<Stop> stops;
  final String id;
  int checked = 0;
  String date = '';
  Trip(Options o)
    : options = o.copy(),
      stops = [],
      id = DateTime.now().microsecondsSinceEpoch.toString();
  Trip.from(Map j)
    : options = Options.from(j['options']),
      id = j['id'],
      date = j['date'],
      checked = j['checked'],
      stops = [for (final s in j['stops']) Stop.from(s)];
  Map<String, dynamic> toJson() => {
    'options': options,
    'id': id,
    'date': date,
    'checked': checked,
    'stops': stops,
  };
  Trip copy() => Trip.from(jsonDecode(jsonEncode(this)));
  int get spent => stops.fold(0, (n, s) => n + s.cost);
  ({int time, int cost}) get homeRide =>
      options.travel(stops.last.spot.point, options.origin);
  int get total => spent + homeRide.cost;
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
        best = Stop(s, t, cost, leg.time, mission);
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
