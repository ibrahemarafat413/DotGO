import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/notification_repository.dart';
import '../../core/repositories/request_repository.dart';
import '../../core/widgets/common.dart';

/// Five tabs: a bottom bar on phones, a side rail on wide screens.
/// Passenger mode: Home, Trips, Map, Requests, Profile.
/// Driver mode:    Home (dashboard), Trips, Map, Alerts, Profile.
class ShellScaffold extends ConsumerWidget {
  const ShellScaffold({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _railWidth = 92.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driver = ref.watch(currentUserProvider).value?.inDriverMode ?? false;
    final unread = ref.watch(unreadCountProvider);
    final incoming = driver ? (ref.watch(incomingRequestsProvider).value?.length ?? 0) : 0;

    final tabs = <({IconData icon, IconData on, String label, int badge})>[
      (icon: Icons.home_outlined, on: Icons.home, label: 'Home', badge: incoming),
      (icon: Icons.table_rows_outlined, on: Icons.table_rows, label: 'Trips', badge: 0),
      (icon: Icons.map_outlined, on: Icons.map, label: 'Map', badge: 0),
      driver
          ? (icon: Icons.notifications_outlined, on: Icons.notifications, label: 'Alerts', badge: unread)
          : (icon: Icons.receipt_long_outlined, on: Icons.receipt_long, label: 'Requests', badge: 0),
      (icon: Icons.person_outline, on: Icons.person, label: 'Profile', badge: 0),
    ];
    Widget badge(int count, IconData icon) =>
        Badge(isLabelVisible: count > 0, label: Text('$count'), child: Icon(icon));
    void go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

    if (isWide(context)) {
      final media = MediaQuery.of(context);
      return Scaffold(
        body: Row(
          children: [
            SizedBox(
              width: _railWidth,
              child: NavigationRail(
                minWidth: _railWidth - 1,
                labelType: NavigationRailLabelType.all,
                leading: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Dot Go',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primary)),
                ),
                selectedIndex: shell.currentIndex,
                onDestinationSelected: go,
                destinations: [
                  for (final t in tabs)
                    NavigationRailDestination(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      icon: badge(t.badge, t.icon),
                      selectedIcon: badge(t.badge, t.on),
                      label: Text(t.label),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              // Tabs measure the space beside the rail, not the whole window.
              child: MediaQuery(
                data: media.copyWith(size: Size(media.size.width - _railWidth, media.size.height)),
                child: shell,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: go,
          destinations: [
            for (final t in tabs)
              NavigationDestination(icon: badge(t.badge, t.icon), selectedIcon: badge(t.badge, t.on), label: t.label),
          ],
        ),
      ),
    );
  }
}

/// Shows one screen in passenger mode and another in driver mode.
class ModeSwitch extends ConsumerWidget {
  const ModeSwitch({super.key, required this.passenger, required this.driver});

  final Widget passenger;
  final Widget driver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inDriverMode = ref.watch(currentUserProvider).value?.inDriverMode ?? false;
    return inDriverMode ? driver : passenger;
  }
}
