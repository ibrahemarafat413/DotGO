import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../data/areas.dart';
import '../utils/format.dart';

typedef GeoPos = ({double lat, double lng});

/// One reading of the device's position. [accuracy] is in metres.
typedef GeoFix = ({double lat, double lng, double accuracy});

/// Location API: the device's own position (GPS on a phone, the browser's
/// location on the web), once or live. Override [locationServiceProvider] in tests.
class LocationService {
  const LocationService();

  Future<void> _ensureAllowed() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw AppException('Location (GPS) is off. Turn it on or choose your area.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw AppException('Location permission is off. Allow it or choose your area.');
    }
  }

  /// Throws an [AppException] with a readable reason if location can't be used.
  Future<GeoPos> current() async {
    await _ensureAllowed();
    try {
      return _keep(await Geolocator.getCurrentPosition(locationSettings: _settings(const Duration(seconds: 30)))
          .timeout(const Duration(seconds: 8)));
    } catch (_) {
      // A computer that has not moved gives no new reading, only its last one.
      if (last != null) return (lat: last!.lat, lng: last!.lng);
    }
    try {
      return _keep(await Geolocator.getCurrentPosition(locationSettings: _settings(_oldest))
          .timeout(const Duration(seconds: 8)));
    } catch (_) {
      throw AppException('Could not read your location. Try again or choose your area.');
    }
  }

  /// The latest reading of this session, from any screen.
  static GeoFix? last;
  static DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const _oldest = Duration(minutes: 10);

  static GeoPos _keep(Position p) {
    _lastAt = DateTime.now();
    last = (lat: p.latitude, lng: p.longitude, accuracy: p.accuracy);
    return (lat: p.latitude, lng: p.longitude);
  }

  /// A browser may answer with a reading up to [maxAge] old. Without this,
  /// Chrome on a computer stays silent until the computer moves.
  static LocationSettings _settings(Duration maxAge, {int metres = 0}) => kIsWeb
      ? WebSettings(accuracy: LocationAccuracy.high, distanceFilter: metres, maximumAge: maxAge)
      : LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: metres);

  /// The position as it changes: a new value every time the device moves 5 m.
  Stream<GeoFix> watch() async* {
    await _ensureAllowed();
    // The device answers only when it moves, so a second screen starts from
    // the reading the first one already has.
    if (last != null && DateTime.now().difference(_lastAt) < _oldest) yield last!;
    yield* Geolocator.getPositionStream(
      locationSettings: _settings(_oldest, metres: 5),
    ).map((p) {
      _keep(p);
      return last!;
    });
  }
}

final locationServiceProvider = Provider<LocationService>((ref) => const LocationService());

/// The user's own live position. GPS runs only while a visible screen watches
/// this. No automatic retry, so a refused permission is not asked for again.
final myLocationProvider = StreamProvider.autoDispose<GeoFix>(
  (ref) => ref.watch(locationServiceProvider).watch(),
  retry: (_, _) => null,
);

/// Whether the maps show the user's own position. Shared by all maps, so once
/// it is on, it stays on from one screen to the next.
final showMeProvider = NotifierProvider<ShowMe, bool>(ShowMe.new);

class ShowMe extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool on) => state = on;
}

/// Straight-line (great-circle) distance in kilometres.
double distanceKm(double lat1, double lng1, double lat2, double lng2) =>
    Geolocator.distanceBetween(lat1, lng1, lat2, lng2) / 1000;

double kmBetween(GeoPos a, GeoPos b) => distanceKm(a.lat, a.lng, b.lat, b.lng);

/// Rough driving minutes in the city for a straight-line distance: roads are
/// about 1.3 times longer, at 30 km/h.
int roughMinutes(double km) => (km * 1.3 / 30 * 60).round().clamp(1, 999);

/// The area whose centre is closest to the position: the user's neighbourhood.
Area nearestArea(double lat, double lng) => kAreas.reduce(
      (a, b) => distanceKm(lat, lng, a.lat, a.lng) <= distanceKm(lat, lng, b.lat, b.lng) ? a : b,
    );
