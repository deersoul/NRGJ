import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'planner.dart';

class Journal {
  final SharedPreferences prefs;
  final Planner planner;
  Options options = Options();
  bool needsOrigin = true;

  Future<void> initializeOrigin(Future<String?> Function() detect) async {
    if (!needsOrigin) return;
    String? city;
    try {
      city = await detect().timeout(const Duration(seconds: 15));
    } catch (_) {
      // Disabled location, a slow fix or unavailable map data defaults to Seoul.
    }
    // Manual selection or a skipped prompt takes precedence over a late fix.
    if (!needsOrigin) return;
    options.setDeparture(city ?? '서울');
    needsOrigin = false;
    await persist();
  }

  Trip? active;
  List<Trip> saved = [], history = [];
  Journal(this.prefs, this.planner) {
    final data = prefs.getString('journal.v1');
    if (data == null) return;
    final j = jsonDecode(data);
    options = Options.from(j['options']);
    needsOrigin = j['needsOrigin'] ?? false;
    if (j['active'] != null) active = Trip.from(j['active']);
    saved = [for (final item in j['saved']) Trip.from(item)];
    history = [for (final item in j['history']) Trip.from(item)];
  }
  Set<String> get visited => {
    for (final t in history) ...t.visited,
    if (active != null) ...active!.visited,
  };
  bool bookmarked(Trip t) => saved.any((s) => s.id == t.id);
  void bookmark(Trip t) {
    if (bookmarked(t)) {
      saved.removeWhere((s) => s.id == t.id);
    } else {
      saved.insert(0, t.copy());
    }
    persist();
  }

  // Keep the unvisited stop separate from bookmarks and visit history.
  Future<bool> saveFirst(Trip trip, {Trip? replacing}) async {
    if (!trip.options.live ||
        trip.shared ||
        trip.checked != 0 ||
        trip.stops.length != 1 ||
        active != replacing ||
        (replacing != null &&
            (!replacing.options.live || replacing.checked != 0))) {
      return false;
    }
    active = trip;
    try {
      if (await persist()) return true;
    } catch (_) {
      // Keep the previous trip available if the new one could not be saved.
    }
    active = replacing;
    return false;
  }

  void closeTrip() {
    final t = active!;
    t.stops.removeRange(t.checked, t.stops.length);
    if (t.checked > 0) {
      t.date = DateTime.now()
          .toIso8601String()
          .substring(0, 10)
          .replaceAll('-', '.');
      history.insert(0, t);
    }
    active = null;
    persist();
  }

  Future<bool> persist() => prefs.setString(
    'journal.v1',
    jsonEncode({
      'options': options,
      'needsOrigin': needsOrigin,
      'active': active,
      'saved': saved,
      'history': history,
    }),
  );
}
