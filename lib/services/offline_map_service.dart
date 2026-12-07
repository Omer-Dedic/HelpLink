import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';

import 'location_service.dart';

enum HelpCategory { hospital, police, pharmacy }

extension HelpCategoryText on HelpCategory {
  String get label => switch (this) {
        HelpCategory.hospital => 'Bolnice i hitna',
        HelpCategory.police => 'Policija',
        HelpCategory.pharmacy => 'Apoteke',
      };

  String get singular => switch (this) {
        HelpCategory.hospital => 'Bolnica / dom zdravlja',
        HelpCategory.police => 'Policijska stanica',
        HelpCategory.pharmacy => 'Apoteka',
      };
}

class HelpPlace {
  final String id;
  final String name;
  final HelpCategory category;
  final double lat;
  final double lng;
  final String? phone;
  final String? address;
  final String? openingHours;

  const HelpPlace({
    required this.id,
    required this.name,
    required this.category,
    required this.lat,
    required this.lng,
    this.phone,
    this.address,
    this.openingHours,
  });

  LatLng get point => LatLng(lat, lng);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.name,
        'lat': lat,
        'lng': lng,
        'phone': phone,
        'address': address,
        'openingHours': openingHours,
      };

  factory HelpPlace.fromJson(Map<String, dynamic> j) => HelpPlace(
        id: j['id'] as String,
        name: j['name'] as String,
        category: HelpCategory.values.byName(j['category'] as String),
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        phone: j['phone'] as String?,
        address: j['address'] as String?,
        openingHours: j['openingHours'] as String?,
      );
}

class CachedRoute {
  final String placeId;
  final double originLat;
  final double originLng;
  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;

  const CachedRoute({
    required this.placeId,
    required this.originLat,
    required this.originLng,
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  Map<String, dynamic> toJson() => {
        'placeId': placeId,
        'originLat': originLat,
        'originLng': originLng,
        'points': points.map((p) => [p.latitude, p.longitude]).toList(),
        'distance': distanceMeters,
        'duration': durationSeconds,
      };

  factory CachedRoute.fromJson(Map<String, dynamic> j) => CachedRoute(
        placeId: j['placeId'] as String,
        originLat: (j['originLat'] as num).toDouble(),
        originLng: (j['originLng'] as num).toDouble(),
        points: (j['points'] as List<dynamic>)
            .map((p) => LatLng(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble()))
            .toList(),
        distanceMeters: (j['distance'] as num).toDouble(),
        durationSeconds: (j['duration'] as num).toDouble(),
      );
}

class OfflinePackInfo {
  final DateTime downloadedAt;
  final double centerLat;
  final double centerLng;
  final int places;
  final int tiles;

  const OfflinePackInfo(this.downloadedAt, this.centerLat, this.centerLng, this.places, this.tiles);
}

/// Offline mape i mjesta pomoći.
///
/// * Mjesta (bolnice, policija, apoteke) preuzimaju se iz OpenStreetMap-a
///   (Overpass API) i čuvaju na uređaju.
/// * Pločice mape se čuvaju u keš flutter_map-a (vrijede 180 dana), pa se
///   mapa okoline prikazuje i bez interneta.
/// * Pješačke rute do najbližih mjesta se izračunaju pri preuzimanju i
///   čuvaju, pa su dostupne offline.
class OfflineMapService {
  static const tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const userAgentPackage = 'com.example.help_link_designed';
  static const _overpassUrl = 'https://overpass-api.de/api/interpreter';
  static const _routingUrl = 'https://routing.openstreetmap.de/routed-foot/route/v1/driving';
  static const placesRadiusMeters = 15000;

  static List<HelpPlace> places = [];
  static Map<String, CachedRoute> routes = {};
  static OfflinePackInfo? packInfo;

  static Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/offline_help');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Poziva se u main() prije prikaza mape.
  static Future<void> initCache() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      BuiltInMapCachingProvider.getOrCreateInstance(
        cacheDirectory: '${docs.path}/map_tiles',
        maxCacheSize: 400 * 1024 * 1024,
        overrideFreshAge: const Duration(days: 180),
      );
    } catch (_) {}
    await loadSaved();
  }

  static Future<void> loadSaved() async {
    try {
      final dir = await _dir();
      final f = File('${dir.path}/places.json');
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        places = (j['places'] as List<dynamic>)
            .map((e) => HelpPlace.fromJson(e as Map<String, dynamic>))
            .toList();
        packInfo = OfflinePackInfo(
          DateTime.fromMillisecondsSinceEpoch(j['downloadedAt'] as int),
          (j['centerLat'] as num).toDouble(),
          (j['centerLng'] as num).toDouble(),
          places.length,
          (j['tiles'] as int?) ?? 0,
        );
      }
      final r = File('${dir.path}/routes.json');
      if (await r.exists()) {
        final list = jsonDecode(await r.readAsString()) as List<dynamic>;
        routes = {
          for (final e in list)
            (e as Map<String, dynamic>)['placeId'] as String: CachedRoute.fromJson(e)
        };
      }
    } catch (_) {}
  }

  // ------------------------------------------------------------------
  // Najbliža mjesta
  // ------------------------------------------------------------------

  static List<(HelpPlace, double)> nearest(double lat, double lng,
      {HelpCategory? category, int limit = 5}) {
    final list = places
        .where((p) => category == null || p.category == category)
        .map((p) => (p, LocationService.distance(lat, lng, p.lat, p.lng)))
        .toList()
      ..sort((a, b) => a.$2.compareTo(b.$2));
    return list.take(limit).toList();
  }

  /// Vraća sačuvanu rutu ako je korisnica blizu mjesta odakle je ruta računata.
  static CachedRoute? cachedRouteFor(String placeId, double lat, double lng) {
    final r = routes[placeId];
    if (r == null) return null;
    final fromOrigin = LocationService.distance(lat, lng, r.originLat, r.originLng);
    return fromOrigin <= 1500 ? r : null;
  }

  // ------------------------------------------------------------------
  // Preuzimanje paketa za offline
  // ------------------------------------------------------------------

  static Future<OfflinePackInfo> downloadPack(
    double lat,
    double lng, {
    void Function(String stage, double progress)? onProgress,
  }) async {
    onProgress?.call('Preuzimanje mjesta pomoći...', 0.02);
    final fetched = await _fetchPlaces(lat, lng);
    places = fetched;

    onProgress?.call('Preuzimanje mape okoline...', 0.1);
    final tiles = await _prefetchTiles(lat, lng, (p) => onProgress?.call('Preuzimanje mape okoline...', 0.1 + p * 0.75));

    onProgress?.call('Računanje ruta do najbliže pomoći...', 0.88);
    final newRoutes = <String, CachedRoute>{};
    for (final cat in HelpCategory.values) {
      for (final (place, _) in nearest(lat, lng, category: cat, limit: 3)) {
        final route = await fetchRoute(lat, lng, place);
        if (route != null) newRoutes[place.id] = route;
      }
    }
    routes = newRoutes;

    final dir = await _dir();
    await File('${dir.path}/places.json').writeAsString(jsonEncode({
      'downloadedAt': DateTime.now().millisecondsSinceEpoch,
      'centerLat': lat,
      'centerLng': lng,
      'tiles': tiles,
      'places': places.map((p) => p.toJson()).toList(),
    }));
    await File('${dir.path}/routes.json')
        .writeAsString(jsonEncode(routes.values.map((r) => r.toJson()).toList()));

    packInfo = OfflinePackInfo(DateTime.now(), lat, lng, places.length, tiles);
    onProgress?.call('Gotovo', 1);
    return packInfo!;
  }

  static Future<List<HelpPlace>> _fetchPlaces(double lat, double lng) async {
    final query = '[out:json][timeout:40];('
        'nwr["amenity"~"^(hospital|clinic|doctors|police|pharmacy)\$"]'
        '(around:$placesRadiusMeters,$lat,$lng);'
        'nwr["healthcare"="hospital"](around:$placesRadiusMeters,$lat,$lng);'
        ');out center tags;';
    final res = await http
        .post(Uri.parse(_overpassUrl),
            headers: {'User-Agent': 'HelpLink/1.0 ($userAgentPackage)'},
            body: {'data': query})
        .timeout(const Duration(seconds: 60));
    if (res.statusCode != 200) {
      throw 'Server za mjesta nije dostupan (${res.statusCode}).';
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final out = <String, HelpPlace>{};
    for (final raw in (data['elements'] as List<dynamic>? ?? [])) {
      final e = raw as Map<String, dynamic>;
      final tags = (e['tags'] as Map<String, dynamic>?) ?? {};
      final center = e['center'] as Map<String, dynamic>?;
      final la = (e['lat'] ?? center?['lat']) as num?;
      final lo = (e['lon'] ?? center?['lon']) as num?;
      if (la == null || lo == null) continue;
      final amenity = (tags['amenity'] ?? tags['healthcare'] ?? '') as String;
      final HelpCategory cat;
      if (amenity == 'police') {
        cat = HelpCategory.police;
      } else if (amenity == 'pharmacy') {
        cat = HelpCategory.pharmacy;
      } else {
        cat = HelpCategory.hospital;
      }
      final street = tags['addr:street'] as String?;
      final number = tags['addr:housenumber'] as String?;
      final city = tags['addr:city'] as String?;
      final address = [
        if (street != null) [street, if (number != null) number].join(' '),
        if (city != null) city,
      ].join(', ');
      final id = '${e['type']}/${e['id']}';
      out[id] = HelpPlace(
        id: id,
        name: (tags['name'] ?? tags['operator'] ?? cat.singular) as String,
        category: cat,
        lat: la.toDouble(),
        lng: lo.toDouble(),
        phone: (tags['phone'] ?? tags['contact:phone']) as String?,
        address: address.isEmpty ? null : address,
        openingHours: tags['opening_hours'] as String?,
      );
    }
    return out.values.toList();
  }

  // ---------------- Pločice mape ----------------

  static (int, int) _tileXY(double lat, double lng, int z) {
    final n = pow(2, z).toDouble();
    final x = ((lng + 180) / 360 * n).floor();
    final latRad = lat * pi / 180;
    final y = ((1 - log(tan(latRad) + 1 / cos(latRad)) / pi) / 2 * n).floor();
    return (x, y);
  }

  static Future<int> _prefetchTiles(
      double lat, double lng, void Function(double) onProgress) async {
    // (zoom, radijus u km) - ukupno ~400 pločica (~6-10 MB)
    const levels = [(11, 20.0), (12, 12.0), (13, 8.0), (14, 5.0), (15, 3.0), (16, 1.5)];
    final urls = <String>[];
    for (final (z, km) in levels) {
      final dLat = km / 111.0;
      final dLng = km / (111.0 * cos(lat * pi / 180));
      final (x1, y1) = _tileXY(lat + dLat, lng - dLng, z);
      final (x2, y2) = _tileXY(lat - dLat, lng + dLng, z);
      for (var x = min(x1, x2); x <= max(x1, x2); x++) {
        for (var y = min(y1, y2); y <= max(y1, y2); y++) {
          urls.add(tileUrl
              .replaceAll('{z}', '$z')
              .replaceAll('{x}', '$x')
              .replaceAll('{y}', '$y'));
        }
      }
    }

    final cache = BuiltInMapCachingProvider.getOrCreateInstance();
    final client = http.Client();
    var done = 0;
    var saved = 0;
    var cursor = 0;

    Future<void> worker() async {
      while (cursor < urls.length) {
        final url = urls[cursor++];
        try {
          final existing = await cache.getTile(url);
          if (existing != null && !existing.metadata.isStale) {
            saved++;
          } else {
            final res = await client.get(Uri.parse(url), headers: {
              'User-Agent': 'flutter_map ($userAgentPackage)',
            }).timeout(const Duration(seconds: 20));
            if (res.statusCode == 200) {
              await cache.putTile(
                url: url,
                metadata: CachedMapTileMetadata(
                  staleAt: DateTime.timestamp().add(const Duration(days: 180)),
                  lastModified: null,
                  etag: res.headers['etag'],
                ),
                bytes: res.bodyBytes,
              );
              saved++;
            }
          }
        } catch (_) {}
        done++;
        onProgress(done / urls.length);
      }
    }

    // Mali broj paralelnih zahtjeva - poštujemo pravila OSM servera.
    await Future.wait([worker(), worker()]);
    client.close();
    return saved;
  }

  // ---------------- Rute ----------------

  static Future<CachedRoute?> fetchRoute(double lat, double lng, HelpPlace place) async {
    try {
      final url = '$_routingUrl/$lng,$lat;${place.lng},${place.lat}'
          '?overview=full&geometries=geojson';
      final res = await http.get(Uri.parse(url), headers: {
        'User-Agent': 'HelpLink/1.0 ($userAgentPackage)',
      }).timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final routesJson = j['routes'] as List<dynamic>?;
      if (routesJson == null || routesJson.isEmpty) return null;
      final r = routesJson.first as Map<String, dynamic>;
      final coords = (r['geometry'] as Map<String, dynamic>)['coordinates'] as List<dynamic>;
      final route = CachedRoute(
        placeId: place.id,
        originLat: lat,
        originLng: lng,
        points: coords
            .map((c) => LatLng(((c as List)[1] as num).toDouble(), (c[0] as num).toDouble()))
            .toList(),
        distanceMeters: (r['distance'] as num).toDouble(),
        durationSeconds: (r['duration'] as num).toDouble(),
      );
      routes[place.id] = route;
      return route;
    } catch (_) {
      return null;
    }
  }
}
