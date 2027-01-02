import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/areas.dart';
import '../../core/data/spot.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/trip_repository.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/map_parts.dart';
import 'choose_area_screen.dart';
import 'results_screen.dart';

/// Drivers leaving from the user's neighbourhood and the areas around it.
class NearbyScreen extends ConsumerStatefulWidget {
  const NearbyScreen({super.key});

  @override
  ConsumerState<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends ConsumerState<NearbyScreen> {
  static const _radii = [2.0, 5.0, 10.0, 20.0];

  GeoPos? _pos;
  Spot? _spot;
  String? _problem;
  bool _locating = false;
  double _radius = 5;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
  }

  Future<void> _locate() async {
    if (!mounted || _locating) return;
    setState(() {
      _locating = true;
      _problem = null;
    });
    try {
      final p = await ref.read(locationServiceProvider).current();
      final spot = Spot.at(p.lat, p.lng);
      ref.read(showMeProvider.notifier).set(true);
      if (mounted) _use(spot);
    } catch (e) {
      if (mounted) setState(() => _problem = friendlyError(e));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _use(Spot s) => setState(() {
        _spot = s;
        _pos = s.pos;
        _problem = null;
      });

  @override
  Widget build(BuildContext context) {
    final pos = _pos;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Drivers near me'),
        actions: [
          IconButton(
            tooltip: 'Use my location',
            onPressed: _locating ? null : _locate,
            icon: const Icon(Icons.my_location),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: pagePadding(context),
        children: [
          AreaField(label: 'Your place', area: _spot, onPicked: _use),
          if (_locating)
            const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_problem!, style: const TextStyle(color: AppColors.danger)),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final r in _radii)
                ChoiceChip(
                  label: Text('${r.toInt()} km'),
                  selected: _radius == r,
                  onSelected: (_) => setState(() => _radius = r),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (pos != null) ..._results(pos),
        ],
      ),
    );
  }

  List<Widget> _results(GeoPos pos) {
    final query = (lat: pos.lat, lng: pos.lng, radiusKm: _radius);
    final me = ref.watch(currentUserProvider).value;
    return ref.watch(nearbyTripsProvider(query)).when(
          loading: () => const [
            Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
          ],
          error: (e, _) => [EmptyState(icon: Icons.wifi_off, message: friendlyError(e))],
          data: (all) {
            final allowed = filterTripsFor(me, [for (final n in all) n.trip]).map((t) => t.id).toSet();
            final near = all.where((n) => allowed.contains(n.trip.id)).toList();
            return [
              _NearbyMap(pos: pos, radiusKm: _radius, near: near),
              const SizedBox(height: 16),
              if (near.isEmpty)
                const EmptyState(
                  icon: Icons.directions_car_outlined,
                  message: 'No drivers near you in the next 7 days.\nTry a wider distance.',
                ),
              for (final n in near) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 6, left: 4),
                  child: Text(
                    n.sameArea ? 'In your area · ${fmtKm(n.distanceKm)}' : '${fmtKm(n.distanceKm)} away',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: n.sameArea ? AppColors.accepted : AppColors.muted,
                    ),
                  ),
                ),
                TripCard(trip: n.trip, onTap: () => context.push(Routes.trip(n.trip.id))),
                const SizedBox(height: 14),
              ],
            ];
          },
        );
  }
}

/// The user, the search circle and one pin per area with the number of drivers.
class _NearbyMap extends StatelessWidget {
  const _NearbyMap({required this.pos, required this.radiusKm, required this.near});

  final GeoPos pos;
  final double radiusKm;
  final List<NearbyTrip> near;

  @override
  Widget build(BuildContext context) {
    final me = LatLng(pos.lat, pos.lng);
    final counts = <String, int>{};
    for (final n in near) {
      counts.update(n.trip.originAreaId, (c) => c + 1, ifAbsent: () => 1);
    }
    const distance = Distance();
    final edge = [for (final b in [0.0, 90.0, 180.0, 270.0]) distance.offset(me, radiusKm * 1000, b)];
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 260,
        child: FlutterMap(
          key: ValueKey((pos, radiusKm)),
          options: MapOptions(
            initialCameraFit: CameraFit.coordinates(coordinates: edge, padding: const EdgeInsets.all(12)),
          ),
          children: [
            const BaseTiles(),
            CircleLayer(
              circles: [
                CircleMarker(
                  point: me,
                  radius: radiusKm * 1000,
                  useRadiusInMeter: true,
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderColor: AppColors.primary.withValues(alpha: 0.5),
                  borderStrokeWidth: 1.5,
                ),
              ],
            ),
            MarkerLayer(
              markers: [
                meMarker(me),
                for (final e in counts.entries)
                  areaMarker(areaById(e.key)!, count: e.value, selected: false, onTap: () {}),
              ],
            ),
            const LiveMeLayer(),
            const MapCredit(),
            const Positioned(left: 10, bottom: 10, child: ZoomButtons(axis: Axis.horizontal)),
          ],
        ),
      ),
    );
  }
}
