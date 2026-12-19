import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../utils/format.dart';

/// Streams the driver's position to [onPosition] while a trip is under way.
/// Runs only while the driver keeps the trip screen open.
class LiveTracker {
  StreamSubscription<Position>? _sub;
  DateTime _lastSent = DateTime.fromMillisecondsSinceEpoch(0);

  bool get running => _sub != null;

  /// Throws an [AppException] with a readable reason if location can't be used.
  Future<void> start(Future<void> Function(double lat, double lng) onPosition) async {
    if (running) return;
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw AppException('Turn on location (GPS) so passengers can follow the car.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw AppException('Location permission is off, so passengers will not see the car on the map.');
    }
    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 30),
    ).listen(
      (p) async {
        // At most one write every 5 seconds, to stay well inside the free quota.
        final now = DateTime.now();
        if (now.difference(_lastSent).inSeconds < 5) return;
        _lastSent = now;
        try {
          await onPosition(p.latitude, p.longitude);
        } catch (e) {
          debugPrint('Live location not sent: $e');
        }
      },
      onError: (Object e) => debugPrint('Location stream error: $e'),
    );
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }
}
