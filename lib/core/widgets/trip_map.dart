import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../app/theme.dart';
import '../data/areas.dart';
import '../models/trip.dart';

/// Pickup and drop-off areas on an OpenStreetMap map, plus the car while the
/// trip is under way. The line is a straight guide, not turn-by-turn directions.
class TripMap extends StatelessWidget {
  const TripMap({super.key, required this.trip, this.height = 200});

  final Trip trip;
  final double height;

  @override
  Widget build(BuildContext context) {
    final from = areaById(trip.originAreaId);
    final to = areaById(trip.destAreaId);
    if (from == null || to == null) return const SizedBox.shrink();
    final a = LatLng(from.lat, from.lng);
    final b = LatLng(to.lat, to.lng);
    final car = (trip.status == 'STARTED' && trip.hasLive) ? LatLng(trip.liveLat!, trip.liveLng!) : null;

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: height,
        child: FlutterMap(
          // Rebuild the camera when the car first appears so it is in view.
          key: ValueKey(car == null),
          options: MapOptions(
            initialCameraFit: CameraFit.coordinates(
              coordinates: [a, b, ?car],
              padding: const EdgeInsets.all(44),
              maxZoom: 15,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.dotgo.dotgo',
            ),
            PolylineLayer(
              polylines: [Polyline(points: [a, b], strokeWidth: 4, color: AppColors.red.withValues(alpha: 0.7))],
            ),
            MarkerLayer(
              markers: [
                Marker(point: a, width: 36, height: 36, child: const _Pin(Icons.trip_origin, AppColors.accepted)),
                Marker(point: b, width: 36, height: 36, child: const _Pin(Icons.location_on, AppColors.red)),
                if (car != null)
                  Marker(point: car, width: 44, height: 44, child: const _Pin(Icons.directions_car, AppColors.ink)),
              ],
            ),
            const SimpleAttributionWidget(source: Text('OpenStreetMap contributors')),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin(this.icon, this.color);

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 6)],
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}
