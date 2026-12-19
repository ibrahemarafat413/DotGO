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
    final incoming = ref.watch(incomingRequestsProvider);
    final activeTrips = trips.where((t) => t.isUpcoming).length;
    final pendingCount = incoming.value?.length ?? 0;
    final firstName = (user?.fullName ?? '').split(' ').first;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 20, 20),
            decoration: const BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(20)),
                  child: const Text('● DRIVER MODE',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text("$firstName's Dashboard",
                          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                    InitialsAvatar(initials: user?.initials ?? '', size: 40),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _Stat('$activeTrips', 'Active Trips'),
                    const SizedBox(width: 10),
                    _Stat('$pendingCount', 'Requests'),
                    const SizedBox(width: 10),
                    _Stat(
                      (rating == null || rating.count == 0) ? '—' : '${rating.avg.toStringAsFixed(1)}★',
                      'Rating',
                      red: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FilledButton.icon(
                  onPressed: () => context.push(Routes.postTrip),
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('Post a New Trip'),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Text('Incoming Requests', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
  const _Stat(this.value, this.label, {this.red = false});

  final String value;
  final String label;
  final bool red;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: TextStyle(
                    color: red ? AppColors.red : Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ),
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
          Row(
            children: [
              const Icon(Icons.place, size: 16, color: AppColors.red),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${r.originName} → ${r.destName} · ${fmtDayTime(r.departureTime)} · ${r.seats} seat',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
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
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _respond(false),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.ink,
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
