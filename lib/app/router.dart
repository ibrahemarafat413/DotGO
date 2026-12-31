import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/repositories/auth_repository.dart';
import '../core/models/trip.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/dashboard/driver_dashboard_screen.dart';
import '../features/home/home_screen.dart';
import '../features/map/map_screen.dart';
import '../features/notifications/alerts_screen.dart';
import '../features/profile/driver_setup_screen.dart';
import '../features/profile/edit_profile_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/profile/ride_preferences_screen.dart';
import '../features/requests/requests_screen.dart';
import '../features/schedule/schedule_screen.dart';
import '../features/search/nearby_screen.dart';
import '../features/shell/shell_scaffold.dart';
import '../features/trips/driver_profile_screen.dart';
import '../features/trips/post_trip_screen.dart';
import '../features/trips/trip_details_screen.dart';
import '../features/trips/trip_passengers_screen.dart';

class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const forgot = '/forgot-password';

  // Tabs. In driver mode: home = dashboard, requests = Alerts.
  static const home = '/home';
  static const schedule = '/trips';
  static const map = '/map';
  static const requests = '/requests';
  static const profile = '/profile';

  // Full-screen pages.
  static const postTrip = '/post-trip';
  static const alerts = '/alerts';
  static const nearby = '/nearby';
  static const editProfile = '/edit-profile';
  static const driverSetup = '/driver-setup';
  static const preferences = '/preferences';
  static String trip(String id) => '/trip/$id';
  static String tripPassengers(String id) => '/trip/$id/passengers';
  static String driver(String uid) => '/driver/$uid';
}

/// Leaves a full-screen page. Opened from a link or refreshed in a browser, the
/// page has nothing under it, so go home instead of to a blank screen.
void closePage(BuildContext context) => context.canPop() ? context.pop() : context.go(Routes.home);

const _publicRoutes = {Routes.splash, Routes.login, Routes.register, Routes.forgot};

/// Re-runs the router's redirect whenever the user signs in or out.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<User?> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<User?> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  final refresh = _AuthRefresh(auth.authStateChanges());
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (loc == Routes.splash) return null; // splash decides where to go
      final signedIn = auth.currentUser != null;
      final isPublic = _publicRoutes.contains(loc);
      if (!signedIn && !isPublic) return Routes.login;
      if (signedIn && isPublic) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(path: Routes.forgot, builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: Routes.postTrip, builder: (_, s) => PostTripScreen(like: s.extra is Trip ? s.extra as Trip : null)),
      GoRoute(path: Routes.alerts, builder: (_, _) => const AlertsScreen()),
      GoRoute(path: Routes.nearby, builder: (_, _) => const NearbyScreen()),
      GoRoute(path: Routes.editProfile, builder: (_, _) => const EditProfileScreen()),
      GoRoute(path: Routes.driverSetup, builder: (_, _) => const DriverSetupScreen()),
      GoRoute(path: Routes.preferences, builder: (_, _) => const RidePreferencesScreen()),
      GoRoute(
        path: '/trip/:id',
        builder: (_, state) => TripDetailsScreen(tripId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'passengers',
            builder: (_, state) => TripPassengersScreen(tripId: state.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(
        path: '/driver/:uid',
        builder: (_, state) => DriverProfileScreen(uid: state.pathParameters['uid']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShellScaffold(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.home,
              builder: (_, _) =>
                  const ModeSwitch(passenger: PassengerHomeScreen(), driver: DriverDashboardScreen()),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.schedule, builder: (_, _) => const ScheduleScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.map, builder: (_, _) => const MapScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.requests,
              builder: (_, _) => const ModeSwitch(passenger: RequestsScreen(), driver: AlertsScreen()),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.profile, builder: (_, _) => const ProfileScreen()),
          ]),
        ],
      ),
    ],
  );
});
