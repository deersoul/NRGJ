import 'dart:convert';
import 'package:flutter/services.dart';
import 'catalog.dart';

// Coordinates in the packaged polygons are in 1/100000 degrees.
// Only load the boundaries after permission and a successful GPS fix.
Future<String?> cityAt(Point point) async {
  final data = await rootBundle.loadString('assets/cities.json');
  return cityInBoundaries(point, jsonDecode(data) as List);
}

String? cityInBoundaries(Point point, List polygons) {
  final x = point.lon * 100000, y = point.lat * 100000;
  if (!x.isFinite || !y.isFinite) return null;
  for (final polygon in polygons) {
    if (x < polygon[1] || y < polygon[2] || x > polygon[3] || y > polygon[4]) {
      continue;
    }
    // Even-odd crossing handles interior holes as well as mainland outlines.
    var inside = false;
    for (final path in polygon[5] as List) {
      final ring = path as List;
      for (int i = 0, j = ring.length - 2; i < ring.length; j = i, i += 2) {
        final ax = ring[i] as int, ay = ring[i + 1] as int;
        final bx = ring[j] as int, by = ring[j + 1] as int;
        if ((ay > y) != (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax) {
          inside = !inside;
        }
      }
    }
    if (inside) return polygon[0] as String;
  }
  return null;
}
