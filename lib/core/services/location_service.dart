import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../data/areas.dart';
import '../utils/format.dart';

typedef GeoPos = ({double lat, double lng});

/// Location API: reads the device position once (GPS on a phone, the browser's
/// location on the web). Override [locationServiceProvider] in tests.
class LocationService {
  const LocationService();

  /// Throws an [AppException] with a readable reason if location can't be used.
  Future<GeoPos> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw AppException('Location (GPS) is off. Turn it on or choose your area.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw AppException('Location permission is off. Allow it or choose your area.');
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      return (lat: p.latitude, lng: p.longitude);
    } catch (_) {
      throw AppException('Could not read your location. Try again or choose your area.');
    }
  }
}

final locationServiceProvider = Provider<LocationService>((ref) => const LocationService());

/// Straight-line (great-circle) distance in kilometres.
double distanceKm(double lat1, double lng1, double lat2, double lng2) =>
    Geolocator.distanceBetween(lat1, lng1, lat2, lng2) / 1000;

/// The area whose centre is closest to the position: the user's neighbourhood.
Area nearestArea(double lat, double lng) => kAreas.reduce(
      (a, b) => distanceKm(lat, lng, a.lat, a.lng) <= distanceKm(lat, lng, b.lat, b.lng) ? a : b,
    );
