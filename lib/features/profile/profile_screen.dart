import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/user_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/initials_avatar.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: userAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
        data: (user) {
          if (user == null) return const Center(child: CircularProgressIndicator());
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    InitialsAvatar(initials: user.initials, size: 72),
                    const SizedBox(height: 12),
                    Text(user.fullName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(user.email, style: const TextStyle(color: AppColors.muted)),
                    Text(user.phone, style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (user.isDriver) ...[
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.red,
                    title: const Text('Driver mode', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(user.inDriverMode ? 'Posting trips and handling requests' : 'Searching for rides'),
                    value: user.inDriverMode,
                    onChanged: (on) async {
                      try {
                        await ref.read(userRepositoryProvider).setMode(user.uid, on ? 'driver' : 'passenger');
                        if (context.mounted) context.go(Routes.home);
                      } catch (e) {
                        if (context.mounted) showError(context, e);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
              _MenuTile(
                icon: Icons.directions_car_outlined,
                title: user.isDriver ? 'Vehicle information' : 'Become a driver',
                subtitle: user.isDriver
                    ? [user.driver?['carModel'], user.driver?['plateNumber']].whereType<String>().join(' · ')
                    : 'Add your car and start offering rides',
                onTap: () => context.push(Routes.driverSetup),
              ),
              _MenuTile(
                icon: Icons.tune,
                title: 'Ride preferences',
                subtitle: 'Who you ride with',
                onTap: () => context.push(Routes.preferences),
              ),
              _MenuTile(
                icon: Icons.edit_outlined,
                title: 'Edit profile',
                subtitle: 'Name, phone, gender',
                onTap: () => context.push(Routes.editProfile),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => ref.read(authRepositoryProvider).signOut(),
                icon: const Icon(Icons.logout),
                label: const Text('Log out'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.red,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: AppColors.red),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (subtitle.isNotEmpty)
                    Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
