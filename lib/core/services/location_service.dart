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
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      return (lat: p.latitude, lng: p.longitude);
    } catch (_) {
      throw AppException('Could not read your location. Try again or choose your area.');
    }
  }

  /// The position as it changes: a new value every time the device moves 5 m.
  Stream<GeoFix> watch() async* {
    await _ensureAllowed();
    yield* Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 5),
    ).map((p) => (lat: p.latitude, lng: p.longitude, accuracy: p.accuracy));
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
