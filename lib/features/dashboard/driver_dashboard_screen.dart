import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/models/ride_request.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/rating_repository.dart';
import '../../core/repositories/request_repository.dart';
import '../../core/repositories/trip_repository.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/initials_avatar.dart';

/// Mockup p.31: dark header with counters, Post a New Trip, and incoming
/// requests with Accept / Reject (Driver Use Cases 5, 6 and 7).
class DriverDashboardScreen extends ConsumerWidget {
  const DriverDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).value;
    final rating = user == null ? null : ref.watch(driverRatingProvider(user.uid)).value;
    final trips = ref.watch(myTripsProvider).value ?? const [];
    final incoming = ref.watch(openRequestsProvider);
    final upcoming = trips.where((t) => t.isCurrent).toList();
    final activeTrips = upcoming.length;
    final pendingCount = incoming.value?.length ?? 0;
    // myTrips is newest first, so the last upcoming one leaves soonest.
    final nextTrip = upcoming.isEmpty ? null : upcoming.last;
    final pad = pagePadding(context, top: 0);
    final firstName = (user?.fullName ?? '').split(' ').first;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(pad.left, MediaQuery.paddingOf(context).top + 18, pad.right, 22),
            color: AppColors.primaryDeep,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Driver mode', style: TextStyle(color: AppColors.accent, fontSize: 14)),
                          const SizedBox(height: 2),
                          Text(firstName.isEmpty ? 'Welcome' : 'Hi, $firstName',
                              style:
                                  const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    InitialsAvatar(initials: user?.initials ?? '', size: 44, onDark: true),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    _Stat('$activeTrips', 'Active trips'),
                    _Stat('$pendingCount', 'New requests'),
                    _Stat((rating == null || rating.count == 0) ? '—' : '${rating.avg.toStringAsFixed(1)} ★', 'Rating'),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => context.push(Routes.postTrip),
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent, foregroundColor: AppColors.ink),
                  icon: const Icon(Icons.add),
                  label: const Text('Post a trip'),
                ),
              ],
            ),
          ),
          Padding(
            padding: pad.copyWith(top: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (nextTrip != null) ...[
                  SectionTitle('Your next trip',
                      action: 'All trips', onAction: () => context.go(Routes.schedule)),
                  TripCard(
                      trip: nextTrip, showStatus: true, onTap: () => context.push(Routes.trip(nextTrip.id))),
                  const SizedBox(height: 26),
                ],
                Row(
                  children: [
                    const Text('Incoming requests', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    if (pendingCount > 0)
                      Text('$pendingCount new', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 12),
                ...incoming.when(
                  loading: () => [const Center(child: CircularProgressIndicator())],
                  error: (e, _) => [Text(friendlyError(e))],
                  data: (list) => list.isEmpty
                      ? [
                          const AppCard(
                            child: Text('No pending requests. New ones appear here in real time.',
                                style: TextStyle(color: AppColors.muted)),
                          ),
                        ]
                      : [
                          for (final r in list)
                            Padding(padding: const EdgeInsets.only(bottom: 12), child: _IncomingCard(request: r)),
                        ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w600)),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
        ],
      ),
    );
  }
}

class _IncomingCard extends ConsumerStatefulWidget {
  const _IncomingCard({required this.request});

  final RideRequest request;

  @override
  ConsumerState<_IncomingCard> createState() => _IncomingCardState();
}

class _IncomingCardState extends ConsumerState<_IncomingCard> {
  bool _busy = false;

  Future<void> _respond(bool accept) async {
    final repo = ref.read(requestRepositoryProvider);
    setState(() => _busy = true);
    try {
      if (accept) {
        await repo.accept(widget.request);
        if (mounted) showInfo(context, '${widget.request.passengerName} is confirmed. Seat reserved.');
      } else {
        await repo.reject(widget.request);
        if (mounted) showInfo(context, 'Request declined.');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _pickupText(RideRequest r) {
    final near = nearestArea(r.pickup!.lat, r.pickup!.lng).name;
    final trip = ref.watch(tripProvider(r.tripId)).value;
    final start = trip == null ? null : startOf(trip);
    if (start == null) return 'Own pickup point near $near';
    return 'Own pickup point near $near, ${fmtKm(kmBetween(r.pickup!, start))} from your start';
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    return AppCard(
      onTap: () => context.push(Routes.trip(r.tripId)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(initials: initialsOf(r.passengerName), size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.passengerName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(fmtAgo(r.createdAt), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
              const StatusChip('PENDING'),
            ],
          ),
          const SizedBox(height: 10),
          RouteLine(from: r.originName, to: r.destName),
          const SizedBox(height: 10),
          Text('${fmtDayTime(r.departureTime)} · ${r.seats} seat',
              style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          if (r.pickup != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  const Icon(Icons.person_pin_circle_outlined, size: 17, color: AppColors.primary),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(_pickupText(r), style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                  ),
                ],
              ),
            ),
          if (r.message.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('"${r.message}"', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _respond(true),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('Accept'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _respond(false),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    foregroundColor: AppColors.danger,
                  ),
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text('Reject'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
