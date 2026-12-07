import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';

class GeoPoint {
  final double lat;
  final double lng;
  final DateTime time;
  final double? accuracy;
  final bool isFresh;

  const GeoPoint(this.lat, this.lng, this.time, {this.accuracy, this.isFresh = true});

  String get mapsLink =>
      'https://maps.google.com/?q=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';

  String get short => '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';
}

/// Dohvat lokacije sa rezervom na posljednju poznatu lokaciju.
/// Radi i u glavnom i u pozadinskom izolatu.
class LocationService {
  static Future<bool> ensurePermission({bool request = true}) async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && request) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  /// Vraća svježu lokaciju; ako nije dostupna u zadanom vremenu,
  /// vraća posljednju poznatu (sistemsku ili sačuvanu u aplikaciji).
  static Future<GeoPoint?> getPosition({
    Duration timeout = const Duration(seconds: 15),
    bool requestPermission = false,
  }) async {
    try {
      if (await ensurePermission(request: requestPermission)) {
        final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best,
          timeLimit: timeout,
        );
        final point = GeoPoint(pos.latitude, pos.longitude, DateTime.now(),
            accuracy: pos.accuracy);
        await _store(point);
        return point;
      }
    } catch (_) {
      // nastavljamo na rezervne izvore
    }
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) {
        final point = GeoPoint(last.latitude, last.longitude,
            last.timestamp ?? DateTime.now(),
            accuracy: last.accuracy, isFresh: false);
        await _store(point);
        return point;
      }
    } catch (_) {}
    return lastStored();
  }

  static Future<void> _store(GeoPoint p) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(PrefKeys.lastLat, p.lat);
    await prefs.setDouble(PrefKeys.lastLng, p.lng);
    await prefs.setInt(PrefKeys.lastTime, p.time.millisecondsSinceEpoch);
  }

  static Future<GeoPoint?> lastStored() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(PrefKeys.lastLat);
    final lng = prefs.getDouble(PrefKeys.lastLng);
    final t = prefs.getInt(PrefKeys.lastTime);
    if (lat == null || lng == null) return null;
    return GeoPoint(lat, lng,
        DateTime.fromMillisecondsSinceEpoch(t ?? DateTime.now().millisecondsSinceEpoch),
        isFresh: false);
  }

  static double distance(double lat1, double lng1, double lat2, double lng2) =>
      Geolocator.distanceBetween(lat1, lng1, lat2, lng2);

  static double bearing(double lat1, double lng1, double lat2, double lng2) =>
      Geolocator.bearingBetween(lat1, lng1, lat2, lng2);

  static String bearingName(double bearing) {
    const names = [
      'sjever', 'sjeveroistok', 'istok', 'jugoistok',
      'jug', 'jugozapad', 'zapad', 'sjeverozapad'
    ];
    final normalized = (bearing + 360) % 360;
    return names[((normalized + 22.5) ~/ 45) % 8];
  }

  static String formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }
}
