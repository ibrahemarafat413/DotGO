import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../app/theme.dart';
import '../data/areas.dart';
import '../data/road_routes.dart';
import '../data/spot.dart';
import '../models/ride_request.dart';
import '../models/trip.dart';
import '../services/location_service.dart';
import '../utils/format.dart';
import 'map_parts.dart';

/// The trip's road route on the map, the pickup points, and the car while the
/// trip is under way.
class TripMap extends StatelessWidget {
  const TripMap({super.key, required this.trip, this.pickups = const [], this.height = 260});

  final Trip trip;
  final List<RideRequest> pickups;
  final double height;

  @override
  Widget build(BuildContext context) {
    final from = areaById(trip.originAreaId);
    final to = areaById(trip.destAreaId);
    if (from == null || to == null) return const SizedBox.shrink();
    final car = (trip.status == 'STARTED' && trip.hasLive) ? LatLng(trip.liveLat!, trip.liveLng!) : null;
    return RouteMap(
      from: from,
      to: to,
      start: trip.startPoint,
      end: trip.endPoint,
      pickups: [
        for (final r in pickups)
          if (r.pickup != null) (name: r.passengerName, at: r.pickup!),
      ],
      car: car,
      height: height,
    );
  }
}

typedef Pickup = ({String name, GeoPos at});

/// Map card of the driving route between two areas, with distance and time.
/// Pinned points are joined to the road by a dashed line.
class RouteMap extends ConsumerStatefulWidget {
  const RouteMap({
    super.key,
    required this.from,
    required this.to,
    this.start,
    this.end,
    this.pickups = const [],
    this.car,
    this.height = 260,
  });

  factory RouteMap.spots({required Spot from, required Spot to, double height = 200}) => RouteMap(
        key: ValueKey((from.pos, to.pos)),
        from: from.area,
        to: to.area,
        start: from.point,
        end: to.point,
        height: height,
      );

  final Area from;
  final Area to;
  final GeoPos? start;
  final GeoPos? end;
  final List<Pickup> pickups;
  final LatLng? car;
  final double height;

  @override
  ConsumerState<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends ConsumerState<RouteMap> {
  final _map = MapController();
  bool _goToMe = false;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  void _showMe() {
    ref.read(showMeProvider.notifier).set(true);
    final fix = ref.read(myLocationProvider);
    if (fix.hasError) {
      ref.invalidate(myLocationProvider);
      showError(context, fix.error!);
    } else if (fix.hasValue) {
      _map.move(LatLng(fix.value!.lat, fix.value!.lng), 15);
    } else {
      _goToMe = true; // as soon as the first position arrives
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(showMeProvider)) {
      ref.listen(myLocationProvider, (_, next) {
        if (!_goToMe) return;
        if (next.hasError) {
          _goToMe = false;
          showError(context, next.error!);
        } else if (next.hasValue) {
          _goToMe = false;
          _map.move(LatLng(next.value!.lat, next.value!.lng), 15);
        }
      });
    }
    final roads = ref.watch(roadRoutesProvider);
    // Wait for the routes (a local file) so the map is built only once. Replacing
    // a map that is still loading cancels its tiles and leaves a grey box.
    if (roads.isLoading) return SizedBox(height: widget.height);
    final road = roads.value?.between(widget.from.id, widget.to.id);
    final start = widget.start?.point ?? widget.from.point;
    final end = widget.end?.point ?? widget.to.point;
    final line = road?.points ?? [start, end];
    final car = widget.car;
    final all = [...line, start, end, for (final p in widget.pickups) p.at.point, ?car];
    final fit = CameraFit.coordinates(
      coordinates: all,
      padding: const EdgeInsets.fromLTRB(36, 70, 62, 36),
      maxZoom: 15,
    );
    return Container(
      height: widget.height,
      clipBehavior: Clip.antiAlias,
      foregroundDecoration:
          BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xFFE9EEEB)),
      child: Stack(
        children: [
          FlutterMap(
            // Rebuild the camera when the route changes or the car first appears.
            key: ValueKey((widget.from.id, widget.to.id, car == null)),
            mapController: _map,
            options: MapOptions(
              initialCameraFit: fit,
              // The page scrolls with one finger; pinch or the buttons zoom.
              interactionOptions:
                  const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate & ~InteractiveFlag.scrollWheelZoom),
            ),
            children: [
              const BaseTiles(),
              PolylineLayer(polylines: [
                ...roadLines(line),
                if (widget.start != null) walkLine(start, line.first),
                if (widget.end != null) walkLine(line.last, end),
              ]),
              MarkerLayer(markers: [
                startMarker(start),
                endMarker(end),
                for (final p in widget.pickups) pickupMarker(p.at.point, label: 'Pick up ${p.name}'),
              ]),
              const LiveMeLayer(),
              if (car != null) MarkerLayer(markers: [carMarker(car)]),
              const MapCredit(),
            ],
          ),
          Positioned(
            right: 10,
            top: 10,
            child: Column(
              children: [
                MapButton(
                  icon: Icons.my_location,
                  tooltip: 'Show me on the map',
                  on: ref.watch(showMeProvider),
                  onPressed: _showMe,
                ),
                const SizedBox(height: 8),
                MapButton(
                  icon: Icons.zoom_out_map,
                  tooltip: 'Show the whole route',
                  onPressed: () => _map.fitCamera(fit),
                ),
              ],
            ),
          ),
          Positioned(left: 10, bottom: 10, child: ZoomButtons(map: _map, axis: Axis.horizontal)),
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
