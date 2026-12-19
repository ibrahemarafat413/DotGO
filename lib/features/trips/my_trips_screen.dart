import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/repositories/trip_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';

/// Driver Use Case 4: Manage Trips.
class MyTripsScreen extends ConsumerWidget {
  const MyTripsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(myTripsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My Trips')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.postTrip),
        backgroundColor: AppColors.red,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Post a trip'),
      ),
      body: trips.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(icon: Icons.error_outline, message: friendlyError(e)),
        data: (all) {
          if (all.isEmpty) {
            return const EmptyState(
              icon: Icons.directions_car_outlined,
              message: 'You have not posted any trips yet.',
            );
          }
          final upcoming = all.where((t) => t.isUpcoming).toList().reversed.toList();
          final past = all.where((t) => !t.isUpcoming).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              if (upcoming.isNotEmpty) const _Header('Upcoming'),
              for (final t in upcoming)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TripCard(trip: t, showStatus: true, onTap: () => context.push(Routes.trip(t.id))),
                ),
              if (past.isNotEmpty) const _Header('Past'),
              for (final t in past)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TripCard(trip: t, showStatus: true, onTap: () => context.push(Routes.trip(t.id))),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
    );
  }
}
