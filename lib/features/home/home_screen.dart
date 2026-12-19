import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/notification_repository.dart';
import '../../core/repositories/request_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/initials_avatar.dart';

/// Passenger home: confirmed upcoming rides and a shortcut to search.
class PassengerHomeScreen extends ConsumerWidget {
  const PassengerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).value;
    final unread = ref.watch(unreadCountProvider);
    final requests = ref.watch(myRequestsProvider).value ?? const [];
    final now = DateTime.now();
    final rides = requests.where((r) => r.status == 'ACCEPTED' && r.departureTime.isAfter(now)).toList()
      ..sort((a, b) => a.departureTime.compareTo(b.departureTime));
    final pending = requests.where((r) => r.isPending && r.departureTime.isAfter(now)).length;
    final firstName = (user?.fullName ?? '').split(' ').first;

    return Scaffold(
      appBar: AppBar(
        title: Text(firstName.isEmpty ? 'Dot Go' : 'Hi, $firstName'),
        actions: [
          IconButton(
            onPressed: () => context.push(Routes.alerts),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Where are you heading?',
                    style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text('Share a ride with someone going your way.', style: TextStyle(color: Colors.white)),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => context.go(Routes.search),
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.red),
                  icon: const Icon(Icons.search),
                  label: const Text('Find a ride'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => context.push(Routes.nearby),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.near_me_outlined),
                  label: const Text('Drivers near me'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text('Upcoming rides', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              if (pending > 0)
                TextButton(onPressed: () => context.go(Routes.requests), child: Text('$pending pending')),
            ],
          ),
          const SizedBox(height: 8),
          if (rides.isEmpty)
            const AppCard(
              child: Text('No confirmed rides yet. Accepted requests show up here.',
                  style: TextStyle(color: AppColors.muted)),
            ),
          for (final r in rides)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                onTap: () => context.push(Routes.trip(r.tripId)),
                child: Column(
                  children: [
                    Row(
                      children: [
                        InitialsAvatar(initials: initialsOf(r.driverName), size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.driverName, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(fmtDayTime(r.departureTime),
                                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                            ],
                          ),
                        ),
                        const StatusChip('ACCEPTED'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    RouteLine(from: r.originName, to: r.destName),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
