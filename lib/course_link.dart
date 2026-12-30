import 'dart:convert';
import 'catalog.dart';
import 'planner.dart';

const appUrl = 'https://deersoul6662.xyz/NRGJ';

/// Versioned, public snapshot. Only encode these fields, never the journal,
/// raw GPS, exact departure label, check-ins, budget or personal preferences.
abstract final class CourseLink {
  static String? tokenFrom(Uri? uri) {
    if (uri == null) return null;
    final path = uri.path;
    if (path == '/NRGJ/course') return '';
    if (path.startsWith('/NRGJ/course/')) {
      return path.substring('/NRGJ/course/'.length);
    }
    if (uri.host == '127.0.0.1' || uri.host == 'localhost') {
      return uri.queryParameters['course'];
    }
    return null;
  }

  static String url(Trip trip) {
    if (trip.stops.isEmpty) throw const FormatException('Empty course');
    final o = trip.options;
    final home = trip.homeRide;
    final data = [
      1,
      o.city,
      o.vehicle,
      o.people,
      o.start,
      home.time,
      home.cost,
      [
        for (final s in trip.stops)
          [
            s.spot.tourId ?? s.spot.id,
            s.arrival,
            s.ride,
            s.fare,
            s.placeCost,
            s.visitMinutes,
          ],
      ],
    ];
    final token = base64Url
        .encode(utf8.encode(jsonEncode(data)))
        .replaceAll('=', '');
    if (decode(token) == null) {
      throw const FormatException('Unsupported course');
    }
    return '$appUrl/course/$token';
  }

  static int _number(Object? n, int min, int max) {
    if (n is int && n >= min && n <= max) return n;
    throw const FormatException();
  }

  static Trip? decode(String token) {
    if (token.length > 4096 || !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(token)) {
      return null;
    }
    try {
      final raw = utf8.decode(base64Url.decode(base64Url.normalize(token)));
      // Only arrays of scalar values are permitted; bound nesting before parsing.
      if (raw.contains('{') || '['.allMatches(raw).length > 42) return null;
      final data = jsonDecode(raw);
      if (data is! List || data.length != 8 || data[0] != 1) return null;
      final city = data[1];
      if (city is! String || !cities.containsKey(city)) return null;
      final o = Options()
        ..setDeparture(city)
        ..vehicle = _number(data[2], 0, 2)
        ..people = _number(data[3], 1, 12)
        ..start = _number(data[4], 0, 1439);
      final home = (
        time: _number(data[5], 0, 1440),
        cost: _number(data[6], 0, 99999999),
      );
      final rows = data[7];
      if (rows is! List || rows.isEmpty || rows.length > 40) return null;
      final stops = <Stop>[];
      final ids = <String>{};
      var earliest = o.start;
      for (final row in rows) {
        if (row is! List || row.length != 6 || row[0] is! String) return null;
        final id = row[0] as String;
        final spot = findSpot('tour/$id') ?? findSpot(id);
        if (spot == null || !ids.add(spot.id)) return null;
        final arrival = _number(row[1], earliest, 2880);
        final ride = _number(row[2], 0, 360);
        final fare = _number(row[3], 0, 99999999);
        final place = _number(row[4], 0, 99999999);
        final stop = Stop(spot, arrival, fare + place, ride, 0, fare)
          ..sharedVisitMinutes = _number(row[5], 1, 1440);
        stops.add(stop);
        earliest = stop.leave;
      }
      return Trip.snapshot(o, stops, token, home);
    } on FormatException {
      return null;
    }
  }
}
