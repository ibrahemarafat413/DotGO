import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/repositories/request_repository.dart';
import '../../core/repositories/trip_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/initials_avatar.dart';

/// Mockup p.35: seats occupied and the confirmed passengers.
class TripPassengersScreen extends ConsumerWidget {
  const TripPassengersScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripProvider(tripId)).value;
    final passengers = ref.watch(tripPassengersProvider(tripId));
    return Scaffold(
      appBar: AppBar(title: const Text('Trip Passengers')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (trip != null)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(18)),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: '${trip.takenSeats}',
                              style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900)),
                          TextSpan(text: '/${trip.totalSeats}', style: const TextStyle(fontSize: 18)),
                        ]),
                        style: const TextStyle(color: Colors.white),
                      ),
                      const Text('Seats occupied', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                  const Spacer(),
                  for (var i = 0; i < trip.totalSeats; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Icon(
                        i < trip.takenSeats ? Icons.person : Icons.person_outline,
                        color: Colors.white.withValues(alpha: i < trip.takenSeats ? 1 : 0.5),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          const Text('Confirmed Passengers', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          ...passengers.when(
            loading: () => [const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))],
            error: (e, _) => [Text(friendlyError(e))],
            data: (list) => [
              for (final r in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    child: Row(
                      children: [
                        InitialsAvatar(initials: initialsOf(r.passengerName), size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.passengerName, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(r.passenger['phone'] as String? ?? '',
                                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                            ],
                          ),
                        ),
                        Text(
                          r.passenger['gender'] == 'female' ? 'Female' : 'Male',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              if (trip != null && trip.availableSeats > 0)
                AppCard(
                  child: Row(
                    children: [
                      const Icon(Icons.add_circle_outline, color: AppColors.muted),
                      const SizedBox(width: 12),
                      Text(
                        '${trip.availableSeats} ${trip.availableSeats == 1 ? 'seat' : 'seats'} available',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
