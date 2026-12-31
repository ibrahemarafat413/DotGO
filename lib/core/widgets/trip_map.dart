import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../app/theme.dart';
import '../data/areas.dart';
import '../data/road_routes.dart';
import '../models/trip.dart';
import 'map_parts.dart';

/// The trip's road route on the map, plus the car while the trip is under way.
class TripMap extends StatelessWidget {
  const TripMap({super.key, required this.trip, this.height = 230});

  final Trip trip;
  final double height;

  @override
  Widget build(BuildContext context) {
    final from = areaById(trip.originAreaId);
    final to = areaById(trip.destAreaId);
    if (from == null || to == null) return const SizedBox.shrink();
    final car = (trip.status == 'STARTED' && trip.hasLive) ? LatLng(trip.liveLat!, trip.liveLng!) : null;
    return RouteMap(from: from, to: to, car: car, height: height);
  }
}

/// Map card of the driving route between two areas, with distance and time.
class RouteMap extends ConsumerWidget {
  const RouteMap({super.key, required this.from, required this.to, this.car, this.height = 230});

  final Area from;
  final Area to;
  final LatLng? car;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roads = ref.watch(roadRoutesProvider);
    // Wait for the routes (a local file) so the map is built only once. Replacing
    // a map that is still loading cancels its tiles and leaves a grey box.
    if (roads.isLoading) return SizedBox(height: height);
    final road = roads.value?.between(from.id, to.id);
    final line = road?.points ?? [from.point, to.point];
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      foregroundDecoration:
          BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xFFE9EEEB)),
      child: Stack(
        children: [
          FlutterMap(
            // Rebuild the camera when the route changes or the car first appears.
            key: ValueKey((from.id, to.id, car == null)),
            options: MapOptions(
              initialCameraFit: CameraFit.coordinates(
                coordinates: [...line, ?car],
                padding: const EdgeInsets.fromLTRB(36, 52, 36, 36),
                maxZoom: 15,
              ),
              // The page scrolls with one finger; pinch or the buttons zoom.
              interactionOptions:
                  const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate & ~InteractiveFlag.scrollWheelZoom),
            ),
            children: [
              const BaseTiles(),
              PolylineLayer(polylines: roadLines(line)),
              MarkerLayer(markers: [
                startMarker(from.point),
                endMarker(to.point),
                if (car != null) carMarker(car!),
              ]),
              const MapCredit(),
            ],
          ),
          if (road != null)
            Positioned(
              left: 10,
              top: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(8)),
                child: Text(road.label,
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500)),
              ),
            ),
        ],
      ),
    );
  }
}
