import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/spot.dart';
import '../../core/models/app_user.dart';
import '../../core/models/trip.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/trip_repository.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';

/// Hides trips the passenger can't or doesn't want to take:
/// full, their own, or a gender mismatch in either direction (FR-12).
/// The table and the map pass [keepFull] and show full trips as "Full".
List<Trip> filterTripsFor(AppUser? me, List<Trip> trips, {bool keepFull = false}) {
  return trips.where((t) {
    if (!keepFull && t.availableSeats < 1) return false;
    if (me == null) return true;
    if (t.driverId == me.uid) return false;
    if (t.passengerGender != 'any' && t.passengerGender != me.gender) return false;
    if (me.rideWithGender != 'any' && t.driver['gender'] != me.rideWithGender) return false;
    return true;
  }).toList();
}

typedef _AroundKey = ({GeoPos from, GeoPos to, DateTime day});

final _aroundProvider = FutureProvider.autoDispose.family<List<NearbyTrip>, _AroundKey>((ref, q) {
  return ref.watch(tripRepositoryProvider).searchAround(from: q.from, to: q.to, day: q.day);
});

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key, required this.from, required this.to, required this.day});

  final Spot from;
  final Spot to;
  final DateTime day;

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  bool _noSmokingOnly = false;

  @override
  Widget build(BuildContext context) {
    final query = (
      originAreaId: widget.from.area.id,
      destAreaId: widget.to.area.id,
      day: DateTime(widget.day.year, widget.day.month, widget.day.day),
    );
    final around = (from: widget.from.pos, to: widget.to.pos, day: query.day);
    final results = ref.watch(tripSearchProvider(query));
    final me = ref.watch(currentUserProvider).value;

    return Scaffold(
      appBar: AppBar(title: Text('${widget.from.area.name} → ${widget.to.area.name}')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: pagePadding(context, top: 0, bottom: 0),
            child: Row(
              children: [
                Text(fmtDay(widget.day), style: const TextStyle(color: AppColors.muted)),
                const Spacer(),
                FilterChip(
                  label: const Text('No smoking'),
                  selected: _noSmokingOnly,
                  onSelected: (v) => setState(() => _noSmokingOnly = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: results.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => EmptyState(icon: Icons.wifi_off, message: friendlyError(e)),
              data: (all) {
                var trips = filterTripsFor(me, all);
                if (_noSmokingOnly) trips = trips.where((t) => !t.smokingAllowed).toList();
                final exact = trips.map((t) => t.id).toSet();
                var close = (ref.watch(_aroundProvider(around)).value ?? const <NearbyTrip>[])
                    .where((n) => !exact.contains(n.trip.id))
                    .toList();
                final allowed = filterTripsFor(me, [for (final n in close) n.trip]).map((t) => t.id).toSet();
                close = close
                    .where((n) => allowed.contains(n.trip.id) && !(_noSmokingOnly && n.trip.smokingAllowed))
                    .toList();
                if (trips.isEmpty && close.isEmpty) {
                  return const EmptyState(
                    icon: Icons.directions_car_outlined,
                    message: 'No trips found for this route and date.\nTry another day.',
                  );
                }
                Widget row(Trip t) {
                  final start = startOf(t);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (start != null && (widget.from.exact || !exact.contains(t.id)))
                          Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 6),
                            child: Text('Starts ${fmtKm(kmBetween(widget.from.pos, start))} from you',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted)),
                          ),
                        TripCard(trip: t, onTap: () => context.push(Routes.trip(t.id))),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(tripSearchProvider(query));
                    ref.invalidate(_aroundProvider(around));
                  },
                  child: ListView(
                    padding: pagePadding(context),
                    children: [
                      for (final t in trips) row(t),
                      if (close.isNotEmpty) ...[
                        SectionTitle(trips.isEmpty ? 'No exact match. Close to your route' : 'Close to your route'),
                        for (final n in close) row(n.trip),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
