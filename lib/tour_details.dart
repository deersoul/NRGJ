import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:html_unescape/html_unescape.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'catalog.dart';

typedef Fields = Map<String, dynamic>;
final _entities = HtmlUnescape();

String plain(Object? value) {
  if (value == null || value == 'null') return '';
  return _entities
      .convert(value.toString())
      .replaceAll(
        RegExp(r'<(?:br\s*/?|/p|/div|/li)>', caseSensitive: false),
        '\n',
      )
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll(RegExp(r'[ \t\u00a0]+'), ' ')
      .replaceAll(RegExp(r' *[\r\n]+ *'), '\n')
      .trim();
}

List<TourPhoto> gallery(Spot spot, List<Fields> photos) {
  final out = <String, TourPhoto>{};
  void add(TourPhoto? p) {
    if (p == null) return;
    final key = p.original.replaceFirst(RegExp(r'_image\d+_'), '_');
    out.putIfAbsent(key, () => p);
  }

  add(spot.photo);
  String path(Object? value) {
    final uri = Uri.tryParse(value?.toString() ?? '');
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host != 'tong.visitkorea.or.kr' ||
        !uri.path.startsWith('/cms/')) {
      return '';
    }
    return uri.path.substring(5);
  }

  for (final row in photos) {
    if (row['contentid'].toString() != spot.tourId) continue;
    final kind = switch (row['cpyrhtDivCd']) {
      'Type1' => 1,
      'Type3' => 3,
      _ => 0,
    };
    final original = path(row['originimgurl']),
        thumb = path(row['smallimageurl']);
    add(
      TourPhoto.parse([
        kind,
        original.isEmpty ? thumb : original,
        thumb.isEmpty ? original : thumb,
      ]),
    );
  }
  return out.values.toList();
}

class VisitInfo {
  final String description, hours, closed, parking, phone;
  final bool partial;
  VisitInfo(
    this.description,
    this.hours,
    this.closed,
    this.parking,
    this.phone,
    this.partial,
  );
  factory VisitInfo.parse(Fields common, Fields intro, {bool partial = false}) {
    String first(List<String> keys) => keys
        .map((k) => plain(intro[k]))
        .firstWhere((v) => v.isNotEmpty, orElse: () => '');
    final parking = first([
      'parkingfood',
      'parkingculture',
      'parkingshopping',
      'parking',
    ]);
    final fee = plain(intro['parkingfee']);
    String sections(String text) => text
        .replaceAll(RegExp(r'[ \t]*(?=\[)'), '\n')
        .replaceAll(RegExp(r'\][ \t]*-[ \t]*'), '] ')
        .replaceAll(RegExp(r'\n+'), '\n')
        .trim();
    final hours =
        sections(
              first(['opentimefood', 'usetimeculture', 'opentime', 'usetime']),
            )
            .replaceAllMapped(
              RegExp(r'(\d)\s*-\s*(?=[가-힣])'),
              (m) => '${m[1]}\n',
            )
            .replaceAll(RegExp(r'^-\s*'), '');
    return VisitInfo(
      plain(common['overview']),
      hours,
      sections(
        first([
          'restdatefood',
          'restdateculture',
          'restdateshopping',
          'restdate',
        ]),
      ),
      [
        if (parking.isNotEmpty) parking,
        if (fee.isNotEmpty && parking != fee) '주차 요금 · ${sections(fee)}',
      ].join('\n'),
      first([
        'infocenterfood',
        'infocenterculture',
        'infocentershopping',
        'infocenter',
      ]),
      partial,
    );
  }
}

class TourDetails {
  // Only the public proxy address is bundled. The web preview uses its own origin.
  static const _server = String.fromEnvironment(
    'TOUR_SERVER',
    defaultValue: kIsWeb
        ? ''
        : 'https://nuzdsrqrppvwmwdavudu.supabase.co/functions/v1/nrgj-tour',
  );

  // The app only needs a public base URL. A backend may live under a path
  // prefix, e.g. /functions/v1/nrgj-tour on Supabase.
  static Uri endpoint(String id, String part, {String server = _server}) {
    final root = server.isEmpty && kIsWeb ? Uri.base.origin : server;
    final base = Uri.parse(root);
    if (!RegExp(r'^\d+$').hasMatch(id) ||
        !const {'common', 'images', 'intro'}.contains(part) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        (base.scheme != 'https' &&
            !(base.scheme == 'http' &&
                const {'localhost', '127.0.0.1', '::1'}.contains(base.host)))) {
      throw StateError('Invalid place service endpoint');
    }
    return base.replace(
      pathSegments: [
        ...base.pathSegments.where((p) => p.isNotEmpty),
        'api',
        'places',
        id,
        part,
      ],
    );
  }

  static final _pending = <String, Future<List<Fields>>>{};
  static final _cache = <String, List<dynamic>>{};
  static SharedPreferences? _prefs;
  static bool get enabled => _prefs != null;
  static Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    try {
      final saved =
          jsonDecode(prefs.getString('tour.details.v1') ?? '{}') as Map;
      for (final e in saved.entries) {
        if (e.value case [int savedAt, List rows]) {
          if (DateTime.now().millisecondsSinceEpoch - savedAt <
              const Duration(days: 1).inMilliseconds) {
            _cache[e.key] = [savedAt, rows];
          }
        }
      }
    } catch (_) {
      _cache.clear();
    }
  }

  static Future<List<Fields>> _load(Spot spot, String part) async {
    final id = spot.tourId;
    if (id == null || !enabled) return [];
    final key = '$id/$part';
    final entry = _cache[key];
    if (entry != null &&
        DateTime.now().millisecondsSinceEpoch - entry[0] < 86400000) {
      return (entry[1] as List).cast<Fields>();
    }
    return _pending.putIfAbsent(key, () async {
      try {
        final rows = await _fetch(spot, part);
        _cache.remove(key);
        _cache[key] = [DateTime.now().millisecondsSinceEpoch, rows];
        while (_cache.length > 120) {
          _cache.remove(_cache.keys.first);
        }
        try {
          await _prefs!.setString('tour.details.v1', jsonEncode(_cache));
        } catch (_) {}
        return rows;
      } finally {
        _pending.remove(key);
      }
    });
  }

  static Future<List<Fields>> _fetch(Spot spot, String part) async {
    final uri = endpoint(spot.tourId!, part);
    final client = http.Client();
    try {
      final request = http.Request('GET', uri)..followRedirects = false;
      request.headers['X-NRGJ'] = '1';
      final resp = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200) throw const FormatException();
      final body = jsonDecode(utf8.decode(resp.bodyBytes));
      if (body is! Map || body['totalCount'] == null) {
        throw const FormatException();
      }
      if (body['totalCount'].toString() == '0') return [];
      final items = body['items']['item'];
      final rows = (items is List ? items : [items]).cast<Fields>();
      final safe = rows
          .where((row) => row['contentid'].toString() == spot.tourId)
          .toList();
      if (safe.isEmpty) throw const FormatException();
      return safe;
    } catch (_) {
      throw StateError('TourAPI unavailable');
    } finally {
      client.close();
    }
  }

  static Future<List<TourPhoto>> photos(Spot spot) async =>
      gallery(spot, await _load(spot, 'images'));
  static Future<String> phone(Spot spot) async {
    try {
      final intro = (await _load(spot, 'intro')).firstOrNull;
      return intro == null ? '' : VisitInfo.parse({}, intro).phone;
    } catch (_) {
      return '';
    }
  }

  static Future<VisitInfo> info(Spot spot) async {
    bool partial = false;
    Future<Fields> one(String part) async {
      try {
        return (await _load(spot, part)).firstOrNull ?? {};
      } catch (_) {
        partial = true;
        return {};
      }
    }

    final data = await Future.wait([one('common'), one('intro')]);
    return VisitInfo.parse(data[0], data[1], partial: partial);
  }
}
