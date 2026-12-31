import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/areas.dart';
import '../../core/models/app_user.dart';
import '../../core/models/trip.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/trip_repository.dart';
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

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key, required this.from, required this.to, required this.day});

  final Area from;
  final Area to;
  final DateTime day;

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  bool _noSmokingOnly = false;

  @override
  Widget build(BuildContext context) {
    final query = (
      originAreaId: widget.from.id,
      destAreaId: widget.to.id,
      day: DateTime(widget.day.year, widget.day.month, widget.day.day),
    );
    final results = ref.watch(tripSearchProvider(query));
    final me = ref.watch(currentUserProvider).value;

    return Scaffold(
      appBar: AppBar(title: Text('${widget.from.name} → ${widget.to.name}')),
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
                if (trips.isEmpty) {
                  return const EmptyState(
                    icon: Icons.directions_car_outlined,
                    message: 'No trips found for this route and date.\nTry another day.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(tripSearchProvider(query)),
                  child: ListView.separated(
                    padding: pagePadding(context),
                    itemCount: trips.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => TripCard(
                      trip: trips[i],
                      onTap: () => context.push(Routes.trip(trips[i].id)),
                    ),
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
