import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

/// The driving route between two areas.
class RoadRoute {
  const RoadRoute({required this.km, required this.minutes, required this.points});

  final double km;

  /// Driving time without traffic.
  final int minutes;
  final List<LatLng> points;

  String get label => '${km.toStringAsFixed(1)} km · about $minutes min';
}

/// Routes between all 20 areas in both directions, computed once with OSRM on
/// OpenStreetMap roads and shipped with the app (assets/data/road_routes.json).
/// So the map follows real streets with no routing server, key or fee.
class RoadRoutes {
  RoadRoutes(this._raw);

  final Map<String, dynamic> _raw;
  final _cache = <String, RoadRoute>{};

  RoadRoute? between(String fromId, String toId) {
    final key = '$fromId|$toId';
    final hit = _cache[key];
    if (hit != null) return hit;
    final row = _raw[key] as List<dynamic>?;
    if (row == null) return null;
    return _cache[key] = RoadRoute(
      km: (row[0] as num).toDouble(),
      minutes: (row[1] as num).toInt(),
      points: decodePolyline(row[2] as String),
    );
  }
}

final roadRoutesProvider = FutureProvider<RoadRoutes>((ref) async {
  final text = await rootBundle.loadString('assets/data/road_routes.json');
  return RoadRoutes(jsonDecode(text) as Map<String, dynamic>);
});

/// Decodes the encoded polyline format (precision 5).
/// Uses only additions and small shifts, so it is safe on the web's 32-bit ops.
List<LatLng> decodePolyline(String s) {
  final out = <LatLng>[];
  var i = 0, lat = 0, lng = 0;
  int next() {
    var shift = 0, result = 0, b = 0;
    do {
      b = s.codeUnitAt(i++) - 63;
      result |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);
    return result.isOdd ? -((result + 1) ~/ 2) : result ~/ 2;
  }

  while (i < s.length) {
    lat += next();
    lng += next();
    out.add(LatLng(lat / 1e5, lng / 1e5));
  }
  return out;
}
