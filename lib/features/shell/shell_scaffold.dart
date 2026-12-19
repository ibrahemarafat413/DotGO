import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/notification_repository.dart';
import '../../core/repositories/request_repository.dart';

/// The 4-tab bottom bar from the mockups.
/// Passenger mode: Home, Search, Requests, Profile.
/// Driver mode:    Home (dashboard), Trips, Alerts, Profile.
class ShellScaffold extends ConsumerWidget {
  const ShellScaffold({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driver = ref.watch(currentUserProvider).value?.inDriverMode ?? false;
    final unread = ref.watch(unreadCountProvider);
    final incoming = driver ? (ref.watch(incomingRequestsProvider).value?.length ?? 0) : 0;

    Widget badge(int count, IconData icon) =>
        Badge(isLabelVisible: count > 0, label: Text('$count'), child: Icon(icon));

    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: driver
            ? [
                NavigationDestination(
                  icon: badge(incoming, Icons.home_outlined),
                  selectedIcon: badge(incoming, Icons.home),
                  label: 'Home',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.directions_car_outlined),
                  selectedIcon: Icon(Icons.directions_car),
                  label: 'Trips',
                ),
                NavigationDestination(
                  icon: badge(unread, Icons.notifications_outlined),
                  selectedIcon: badge(unread, Icons.notifications),
                  label: 'Alerts',
                ),
                const NavigationDestination(
                    icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
              ]
            : const [
                NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
                NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
                NavigationDestination(
                    icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Requests'),
                NavigationDestination(
                    icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
              ],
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
