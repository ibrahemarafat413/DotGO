import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/models/ride_request.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/notification_repository.dart';
import '../../core/repositories/request_repository.dart';
import '../../core/repositories/trip_repository.dart';
import '../../core/services/clock.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../search/results_screen.dart';
import '../search/search_form.dart';

/// Passenger home: search, the next confirmed ride and the next departures.
class PassengerHomeScreen extends ConsumerWidget {
  const PassengerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).value;
    final unread = ref.watch(unreadCountProvider);
    final requests = ref.watch(myRequestsProvider).value ?? const [];
    ref.watch(clockProvider);
    final now = DateTime.now();
    // The trip decides, not only the clock: a ride stays here while it is under
    // way and leaves as soon as the driver ends it.
    final rides = requests.where((r) {
      if (r.status != 'ACCEPTED' || r.departureTime.isBefore(now.subtract(const Duration(hours: 6)))) return false;
      final trip = ref.watch(tripProvider(r.tripId)).value;
      return trip == null ? r.departureTime.isAfter(now) : trip.isCurrent;
    }).toList()..sort((a, b) => a.departureTime.compareTo(b.departureTime));
    final pending = requests.where((r) => r.isPending && r.departureTime.isAfter(now)).length;
    final upcoming = ref.watch(upcomingTripsProvider);
    final next = filterTripsFor(
      user,
      upcoming.value ?? const [],
    ).where((t) => t.departureTime.isAfter(now)).take(4).toList();
    final firstName = (user?.fullName ?? '').split(' ').first;
    final pad = pagePadding(context, top: 0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            Stack(
              children: [
                // The green band ends behind the search card.
                const Positioned.fill(bottom: 120, child: ColoredBox(color: AppColors.primaryDeep)),
                Padding(
                  padding: EdgeInsets.fromLTRB(pad.left, MediaQuery.paddingOf(context).top + 14, pad.right, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              firstName.isEmpty ? 'Welcome' : 'Hi, $firstName',
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Alerts',
                            onPressed: () => context.push(Routes.alerts),
                            color: Colors.white,
                            icon: Badge(
                              isLabelVisible: unread > 0,
                              label: Text('$unread'),
                              child: const Icon(Icons.notifications_outlined),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Where are you heading?',
                        style: TextStyle(color: Colors.white, fontSize: 26, height: 1.25, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 20),
                      const SearchForm(),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: pad.copyWith(top: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppCard(
                    onTap: () => context.push(Routes.nearby),
                    child: const Row(
                      children: [
                        Icon(Icons.near_me_outlined, color: AppColors.primary),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Drivers near me', style: TextStyle(fontWeight: FontWeight.w600)),
                              Text(
                                'See who leaves from your area',
                                style: TextStyle(fontSize: 13, color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: AppColors.muted),
                      ],
                    ),
                  ),
                  if (rides.isNotEmpty || pending > 0) ...[
                    const SizedBox(height: 26),
                    SectionTitle(
                      rides.isEmpty ? 'Your rides' : 'Your next ride',
                      action: pending > 0 ? '$pending pending' : null,
                      onAction: () => context.go(Routes.requests),
                    ),
                    if (rides.isEmpty)
                      const Text(
                        'Waiting for the driver to accept your request.',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    for (final r in rides)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RideTicket(
                          ride: r,
                          started: ref.watch(tripProvider(r.tripId)).value?.status == 'STARTED',
                        ),
                      ),
                  ],
                  const SizedBox(height: 26),
                  SectionTitle('Next departures', action: 'Full table', onAction: () => context.go(Routes.schedule)),
                  if (upcoming.isLoading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (upcoming.hasError)
                    Text(friendlyError(upcoming.error!), style: const TextStyle(color: AppColors.danger))
                  else if (next.isEmpty)
                    const AppCard(
                      child: Text('No trips in the next 7 days yet.', style: TextStyle(color: AppColors.muted)),
                    ),
                  for (final t in next)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TripCard(trip: t, onTap: () => context.push(Routes.trip(t.id))),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A confirmed ride, on sign green so it stands apart from open trips.
class _RideTicket extends StatelessWidget {
  const _RideTicket({required this.ride, required this.started});

  final RideRequest ride;
  final bool started;

  @override
  Widget build(BuildContext context) {
    final left = fmtIn(ride.departureTime);
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.trip(ride.tripId)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      fmtDayTime(ride.departureTime),
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    started ? 'On the way' : (left == 'now' ? 'Driver is late' : 'Leaves $left'),
                    style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              RouteLine(from: ride.originName, to: ride.destName, onDark: true),
              const SizedBox(height: 12),
              Text('With ${ride.driverName}', style: const TextStyle(color: Colors.white, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}
