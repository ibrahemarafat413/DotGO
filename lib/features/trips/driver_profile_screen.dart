import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/repositories/rating_repository.dart';
import '../../core/repositories/user_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/initials_avatar.dart';

/// Mockup p.36: the driver's public profile and vehicle.
class DriverProfileScreen extends ConsumerWidget {
  const DriverProfileScreen({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(userByIdProvider(uid));
    return Scaffold(
      appBar: AppBar(title: const Text('Driver Profile')),
      body: userAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(icon: Icons.error_outline, message: friendlyError(e)),
        data: (user) {
          if (user == null) return const EmptyState(icon: Icons.person_off_outlined, message: 'Driver not found.');
          final car = user.driver ?? const {};
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    InitialsAvatar(initials: user.initials, size: 76),
                    const SizedBox(height: 12),
                    Text(user.fullName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    if (user.driverVerified)
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified, size: 16, color: AppColors.accepted),
                            SizedBox(width: 4),
                            Text('Verified Driver',
                                style: TextStyle(color: AppColors.accepted, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      ratingLabel(ref.watch(driverRatingProvider(uid)).value),
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Vehicle Information', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    _Row('Make & Model', '${car['carModel'] ?? '—'}'),
                    _Row('Color', '${car['carColor'] ?? '—'}'),
                    _Row('Plate Number', '${car['plateNumber'] ?? '—'}'),
                    _Row('Seats Available', '${car['seatCapacity'] ?? '—'} passengers'),
                    _Row('AC', car['hasAC'] == true ? 'Yes' : 'No'),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: AppColors.muted)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
