import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/user_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';

/// Mockup p.32: gender preferences (FR-12).
class RidePreferencesScreen extends ConsumerStatefulWidget {
  const RidePreferencesScreen({super.key});

  @override
  ConsumerState<RidePreferencesScreen> createState() => _RidePreferencesScreenState();
}

class _RidePreferencesScreenState extends ConsumerState<RidePreferencesScreen> {
  late String _rideWith;
  late String _passengers;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider).value;
    _rideWith = user?.rideWithGender ?? 'any';
    _passengers = user?.passengerGenderPref ?? 'any';
  }

  Future<void> _save() async {
    final user = ref.read(currentUserProvider).value;
    if (user == null) return;
    try {
      await ref
          .read(userRepositoryProvider)
          .setPreferences(user.uid, rideWithGender: _rideWith, passengerGender: _passengers);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDriver = ref.watch(currentUserProvider).value?.isDriver ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('Ride Preferences')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const _Label('I PREFER TO RIDE WITH'),
          for (final o in const [
            ('male', 'Male only', 'Only match with male drivers'),
            ('female', 'Female only', 'Only match with female drivers'),
            ('any', 'Any', 'No gender preference'),
          ])
            OptionTile(
              title: o.$2,
              subtitle: o.$3,
              selected: _rideWith == o.$1,
              onTap: () {
                setState(() => _rideWith = o.$1);
                _save();
              },
            ),
          if (isDriver) ...[
            const SizedBox(height: 12),
            const _Label('I PREFER PASSENGERS WHO ARE'),
            for (final o in const [
              ('male', 'Male only', 'Accept only male passengers'),
              ('female', 'Female only', 'Accept only female passengers'),
              ('any', 'Any', 'Accept all passengers'),
            ])
              OptionTile(
                title: o.$2,
                subtitle: o.$3,
                selected: _passengers == o.$1,
                onTap: () {
                  setState(() => _passengers = o.$1);
                  _save();
                },
              ),
            const Text(
              'Used as the default when you post a trip. You can change it per trip.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 4),
      child: Text(text,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 0.6)),
    );
  }
}
