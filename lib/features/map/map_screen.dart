import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/areas.dart';
import '../../core/data/road_routes.dart';
import '../../core/models/trip.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/trip_repository.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/map_parts.dart';
import '../search/results_screen.dart';

/// All of the coming week's trips on one map. Tap an area to see what leaves
/// from it; tap a trip to draw its road.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  static const _amman = LatLng(31.975, 35.885);
  final _map = MapController();
  final _cards = ScrollController();
  int _days = 7;
  String? _areaId;
  String? _tripId;
  bool _follow = true;
  bool _placed = false; // the camera has gone to me once

  @override
  void initState() {
    super.initState();
    // The map opens on the user's own position.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(showMeProvider.notifier).set(true);
    });
  }

  @override
  void dispose() {
    _map.dispose();
    _cards.dispose();
    super.dispose();
  }

  void _rewind() {
    if (_cards.hasClients) _cards.jumpTo(0);
  }

  void _pickArea(Area a) {
    setState(() {
      _areaId = _areaId == a.id ? null : a.id;
      _tripId = null;
    });
    _rewind();
  }

  void _pickTrip(Trip t, bool wide) {
    final off = _tripId == t.id;
    setState(() => _tripId = off ? null : t.id);
    if (off) return;
    final a = areaById(t.originAreaId), b = areaById(t.destAreaId);
    if (a == null || b == null) return;
    final road = ref.read(roadRoutesProvider).value?.between(a.id, b.id);
    _map.fitCamera(CameraFit.coordinates(
      coordinates: road?.points ?? [a.point, b.point],
      padding: wide ? const EdgeInsets.all(80) : const EdgeInsets.fromLTRB(48, 90, 60, 250),
      maxZoom: 15,
    ));
  }

  /// Blue dot on, and the map moves with me until I drag it away.
  void _followMe() {
    if (ref.read(myLocationProvider).hasError) ref.invalidate(myLocationProvider);
    ref.read(showMeProvider.notifier).set(true);
    setState(() => _follow = true);
    final fix = ref.read(myLocationProvider).value;
    if (fix != null) _map.move(LatLng(fix.lat, fix.lng), _map.camera.zoom < 14 ? 15 : _map.camera.zoom);
  }

  void _zoom(double by) => _map.move(_map.camera.center, (_map.camera.zoom + by).clamp(9, 18));

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final me = ref.watch(currentUserProvider).value;
    final showMe = ref.watch(showMeProvider) && TickerMode.valuesOf(context).enabled;
    final here = showMe ? ref.watch(myLocationProvider) : const AsyncValue<GeoFix>.loading();
    if (showMe) {
      ref.listen(myLocationProvider, (_, next) {
        final fix = next.value;
        if (fix == null || !_follow || _tripId != null) return;
        _map.move(LatLng(fix.lat, fix.lng), _placed ? _map.camera.zoom : 13);
        _placed = true;
      });
    }
    final roads = ref.watch(roadRoutesProvider).value;
    final async = ref.watch(upcomingTripsProvider);
    final now = DateTime.now();
    final until = DateTime(now.year, now.month, now.day + _days);
    final open = (async.value ?? const <Trip>[])
        .where((t) => t.departureTime.isAfter(now) && t.departureTime.isBefore(until))
        .where((t) => areaById(t.originAreaId) != null && areaById(t.destAreaId) != null)
        .toList();
    final trips = (me?.inDriverMode ?? false) ? open : filterTripsFor(me, open, keepFull: true);

    final counts = <String, int>{};
    for (final t in trips) {
      counts.update(t.originAreaId, (c) => c + 1, ifAbsent: () => 1);
    }
    final listed = _areaId == null ? trips : trips.where((t) => t.originAreaId == _areaId).toList();
    Trip? chosen;
    for (final t in listed) {
      if (t.id == _tripId) chosen = t;
    }
    List<LatLng> path(Trip t) =>
        roads?.between(t.originAreaId, t.destAreaId)?.points ??
        [areaById(t.originAreaId)!.point, areaById(t.destAreaId)!.point];
    double? awayKm(Trip t) {
      final fix = here.value, start = startOf(t);
      return fix == null || start == null ? null : distanceKm(fix.lat, fix.lng, start.lat, start.lng);
    }

    final faint = <String, Trip>{for (final t in listed) '${t.originAreaId}|${t.destAreaId}': t};
    // Busy areas last, so their markers stay on top.
    final areas = [...kAreas]..sort((a, b) {
        if (a.id == _areaId) return 1;
        if (b.id == _areaId) return -1;
        return (counts[a.id] ?? 0).compareTo(counts[b.id] ?? 0);
      });

    final map = Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: _amman,
            initialZoom: 11.6,
            minZoom: 9,
            maxZoom: 18,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            onPositionChanged: (_, byHand) {
              if (byHand && _follow) setState(() => _follow = false);
            },
            onTap: (_, _) => setState(() {
              _areaId = null;
              _tripId = null;
            }),
          ),
          children: [
            const BaseTiles(),
            PolylineLayer(polylines: [
              if (chosen == null)
                for (final t in faint.values)
                  Polyline(points: path(t), strokeWidth: 3.5, color: AppColors.primary.withValues(alpha: 0.45)),
              if (chosen != null) ...[
                ...roadLines(path(chosen)),
                if (chosen.startPoint != null) walkLine(chosen.startPoint!.point, path(chosen).first),
                if (chosen.endPoint != null) walkLine(path(chosen).last, chosen.endPoint!.point),
              ],
            ]),
            MarkerLayer(markers: [
              if (chosen == null)
                for (final a in areas)
                  areaMarker(a, count: counts[a.id] ?? 0, selected: a.id == _areaId, onTap: () => _pickArea(a))
              else ...[
                startMarker(startOf(chosen)!.point),
                endMarker(endOf(chosen)!.point),
              ],
            ]),
            const LiveMeLayer(),
            MapCredit(alignment: wide ? Alignment.bottomRight : Alignment.topLeft),
          ],
        ),
        Positioned(
          right: 12,
          top: 12,
          child: Column(
            children: [
              MapButton(
                icon: _follow && here.hasValue ? Icons.my_location : Icons.location_searching,
                tooltip: 'My location',
                on: _follow && here.hasValue,
                onPressed: _followMe,
              ),
              const SizedBox(height: 8),
              MapButton(icon: Icons.add, tooltip: 'Zoom in', onPressed: () => _zoom(1)),
              const SizedBox(height: 8),
              MapButton(icon: Icons.remove, tooltip: 'Zoom out', onPressed: () => _zoom(-1)),
            ],
          ),
        ),
        if (showMe)
          Positioned(
            left: 12,
            top: wide ? 12 : 30,
            right: 68,
            child: Align(alignment: Alignment.topLeft, child: _LiveChip(fix: here, onRetry: _followMe)),
          ),
      ],
    );

    final title = Text(
      async.isLoading
          ? 'Loading trips…'
          : async.hasError
              ? friendlyError(async.error!)
              : _areaId == null
                  ? '${_n(trips.length, 'trip')} from ${_n(counts.length, 'area')}'
                  : '${_n(listed.length, 'trip')} from ${areaById(_areaId!)!.name}',
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    );
    Widget card(Trip t) => _MapTripCard(
          trip: t,
          road: roads?.between(t.originAreaId, t.destAreaId),
          selected: t.id == _tripId,
          awayKm: awayKm(t),
          onTap: () => _pickTrip(t, wide),
        );
    const none = Text('Nothing leaves from here in this period. Tap another area.',
        style: TextStyle(fontSize: 13, color: AppColors.muted));

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const Text('Map'),
        actions: [
          SegmentedButton<int>(
            style: const ButtonStyle(
                visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            segments: const [
              ButtonSegment(value: 1, label: Text('Today')),
              ButtonSegment(value: 7, label: Text('7 days')),
            ],
            selected: {_days},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() {
              _days = s.first;
              _tripId = null;
            }),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: wide
          ? Row(
              children: [
                SizedBox(
                  width: 340,
                  child: ListView(
                    controller: _cards,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    children: [
                      title,
                      const SizedBox(height: 12),
                      if (listed.isEmpty && async.hasValue) none,
                      for (final t in listed) Padding(padding: const EdgeInsets.only(bottom: 10), child: card(t)),
                    ],
                  ),
                ),
                Expanded(child: map),
              ],
            )
          : Stack(
              children: [
                Positioned.fill(child: map),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.only(top: 14, bottom: 14),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                      boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 14)],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: title),
                        const SizedBox(height: 10),
                        if (listed.isEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                            child: async.hasValue ? none : const SizedBox(height: 8),
                          )
                        else
                          SingleChildScrollView(
                            controller: _cards,
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.only(left: 20, right: 10),
                            child: Row(
                              children: [
                                for (final t in listed.take(30))
                                  Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: SizedBox(width: 278, child: card(t)),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

String _n(int n, String word) => '$n $word${n == 1 ? '' : 's'}';

/// Says that the blue dot is live and where it is, or why it is missing.
class _LiveChip extends StatelessWidget {
  const _LiveChip({required this.fix, required this.onRetry});

  final AsyncValue<GeoFix> fix;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final f = fix.value;
    final text = fix.hasError
        ? friendlyError(fix.error!)
        : f == null
            ? 'Finding you…'
            : 'You, live · near ${nearestArea(f.lat, f.lng).name} · ±${f.accuracy.round()} m';
    return Material(
      color: Colors.white,
      elevation: 2,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: fix.hasError ? onRetry : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(fix.hasError ? Icons.location_off_outlined : Icons.circle,
                  size: fix.hasError ? 16 : 10, color: fix.hasError ? AppColors.danger : LiveMeLayer.blue),
              const SizedBox(width: 7),
              Flexible(child: Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500))),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapTripCard extends StatelessWidget {
  const _MapTripCard({required this.trip, required this.road, required this.selected, required this.onTap, this.awayKm});

  final Trip trip;
  final RoadRoute? road;

  /// From the user's own position to where the trip starts.
  final double? awayKm;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 12, color: AppColors.muted);
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? AppColors.primary : AppColors.line, width: selected ? 2 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(fmtDayTime(trip.departureTime),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                    Text(fmtPrice(trip.pricePerSeat),
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              RouteLine(from: trip.originName, to: trip.destName),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      [seatsLeft(trip.availableSeats), if (awayKm != null) '${fmtKm(awayKm!)} from you' else if (road != null) '${road!.km.toStringAsFixed(1)} km'].join(' · '),
                      style: small,
                    ),
                  ),
                  TextButton(onPressed: () => context.push(Routes.trip(trip.id)), child: const Text('Details')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
