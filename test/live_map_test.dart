// What the user sees: the live blue dot, the exact-point picker and the fixes.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dotgo/app/router.dart';
import 'package:dotgo/core/data/spot.dart';
import 'package:dotgo/core/models/app_user.dart';
import 'package:dotgo/core/models/ride_request.dart';
import 'package:dotgo/core/models/trip.dart';
import 'package:dotgo/core/repositories/auth_repository.dart';
import 'package:dotgo/core/repositories/request_repository.dart';
import 'package:dotgo/core/repositories/trip_repository.dart';
import 'package:dotgo/core/services/location_service.dart';
import 'package:dotgo/core/utils/format.dart';
import 'package:dotgo/features/dashboard/driver_dashboard_screen.dart';
import 'package:dotgo/features/map/map_screen.dart';
import 'package:dotgo/features/search/choose_area_screen.dart';
import 'package:dotgo/features/trips/post_trip_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _driver = AppUser(
  uid: 'd1', fullName: 'Ahmed', email: '', phone: '', gender: 'male', isDriver: true, activeMode: 'driver',
  driver: {'carModel': 'Kia', 'seatCapacity': 4},
);

class _Device extends LocationService {
  _Device(this.gps, {this.here});
  final Stream<GeoFix> gps;
  final GeoPos? here;
  @override
  Stream<GeoFix> watch() => gps;
  @override
  Future<GeoPos> current() async => here ?? (throw AppException('Location permission is off.'));
}

void main() {
  late StreamController<GeoFix> gps;
  setUp(() => gps = StreamController<GeoFix>.broadcast());

  Future<void> tick(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void bigScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1800, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  Future<void> open(WidgetTester tester, Widget screen, {LocationService? device, FakeFirebaseFirestore? db}) async {
    bigScreen(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db ?? FakeFirebaseFirestore()),
        locationServiceProvider.overrideWithValue(device ?? _Device(gps.stream)),
        currentUserProvider.overrideWith((ref) => Stream.value(_driver)),
        upcomingTripsProvider.overrideWith((ref) => Stream.value(const <Trip>[])),
      ],
      child: MaterialApp(home: screen),
    ));
    await tick(tester);
  }

  MapCamera camera(WidgetTester tester) => MapCamera.of(tester.element(find.byType(MarkerLayer).first));

  testWidgets('the map goes to my real position and follows me as I move', (tester) async {
    await open(tester, const MapScreen());
    expect(find.text('Finding you…'), findsOneWidget);
    gps.add((lat: 31.9862, lng: 35.9012, accuracy: 12));
    await tick(tester);
    expect(find.text('You, live · near Sports City · ±12 m'), findsOneWidget);
    expect(camera(tester).center.latitude, closeTo(31.9862, 0.0005));
    gps.add((lat: 31.9930, lng: 35.8480, accuracy: 9));
    await tick(tester);
    expect(find.textContaining('near Khalda'), findsOneWidget);
    expect(camera(tester).center.longitude, closeTo(35.8480, 0.0005));
  });

  testWidgets('after I drag the map it stops following, until I tap My location', (tester) async {
    await open(tester, const MapScreen());
    gps.add((lat: 31.9862, lng: 35.9012, accuracy: 12));
    await tick(tester);
    await tester.drag(find.byType(FlutterMap), const Offset(200, 200));
    await tick(tester);
    final moved = camera(tester).center;
    gps.add((lat: 31.9930, lng: 35.8480, accuracy: 9));
    await tick(tester);
    expect(camera(tester).center.latitude, closeTo(moved.latitude, 0.0005));
    await tester.tap(find.byTooltip('My location'));
    await tick(tester);
    expect(camera(tester).center.longitude, closeTo(35.8480, 0.0005));
  });

  testWidgets('without permission the map says why and still works', (tester) async {
    await open(tester, const MapScreen(), device: _Device(Stream.error(AppException('Location permission is off.'))));
    expect(find.text('Location permission is off.'), findsOneWidget);
    expect(find.byType(FlutterMap), findsOneWidget);
  });

  Future<Spot?> Function() picker(WidgetTester tester) {
    Spot? result;
    return () async {
      await tester.tap(find.text('go'));
      await tick(tester);
      return result;
    };
  }

  testWidgets('My current location returns my exact point, not the centre of an area', (tester) async {
    Spot? got;
    await open(
      tester,
      Builder(builder: (c) => TextButton(onPressed: () async => got = await pickSpot(c), child: const Text('go'))),
      device: _Device(gps.stream, here: (lat: 31.9862, lng: 35.9012)),
    );
    await picker(tester)();
    await tester.tap(find.text('My current location'));
    await tick(tester);
    expect(got!.exact, isTrue);
    expect(got!.pos, (lat: 31.9862, lng: 35.9012));
    expect(got!.area.name, 'Sports City');
  });

  testWidgets('the pin on the map returns the point under it', (tester) async {
    Spot? got;
    await open(
      tester,
      Builder(builder: (c) => TextButton(onPressed: () async => got = await pickSpot(c), child: const Text('go'))),
    );
    await picker(tester)();
    await tester.tap(find.text('Pin on the map'));
    await tick(tester);
    await tester.drag(find.byType(FlutterMap), const Offset(0, 120));
    await tick(tester);
    final before = camera(tester);
    await tester.tap(find.byTooltip('Zoom in'));
    await tick(tester);
    expect(camera(tester).zoom, closeTo(before.zoom + 1, 0.01));
    await tester.tap(find.byTooltip('Zoom out'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Zoom out'));
    await tick(tester);
    expect(camera(tester).zoom, closeTo(before.zoom - 1, 0.01));
    expect(camera(tester).center.latitude, closeTo(before.center.latitude, 0.0001)); // the pin has not moved
    final under = camera(tester).center;
    await tester.tap(find.text('Use this point'));
    await tick(tester);
    expect(got!.lat, closeTo(under.latitude, 0.0001));
    expect(got!.lng, closeTo(under.longitude, 0.0001));
  });

  testWidgets('the driver\'s home hides requests for trips that have left', (tester) async {
    final db = FakeFirebaseFirestore();
    RideRequest r(String name, Duration leaves) => RideRequest(
          id: name, tripId: 't', driverId: 'd1', passengerId: name, passenger: {'name': name},
          trip: {'departureTime': Timestamp.fromDate(DateTime.now().add(leaves)), 'originName': 'A', 'destName': 'B'},
          seats: 1, message: '', status: 'PENDING', rejectReason: '', createdAt: DateTime.now(),
        );
    bigScreen(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        currentUserProvider.overrideWith((ref) => Stream.value(_driver)),
        myTripsProvider.overrideWith((ref) => Stream.value(const [])),
        incomingRequestsProvider.overrideWith((ref) => Stream.value([
              r('Anas', const Duration(minutes: -10)),
              r('Huda', const Duration(minutes: 40)),
            ])),
      ],
      child: const MaterialApp(home: DriverDashboardScreen()),
    ));
    await tick(tester);
    expect(find.text('Huda'), findsOneWidget);
    expect(find.text('Anas'), findsNothing);
    expect(find.text('1 new'), findsOneWidget);
  });

  testWidgets('posting from a page opened by its link goes home, not to a blank screen', (tester) async {
    bigScreen(tester);
    final db = FakeFirebaseFirestore();
    final old = await db.collection('trips').add({
      'driverId': 'd1', 'originAreaId': 'khalda', 'destAreaId': 'abdali', 'totalSeats': 2, 'pricePerSeat': 1.5,
      'departureTime': Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 1))), 'status': 'COMPLETED',
    });
    final like = Trip.fromDoc(await old.get());
    final container = ProviderContainer(overrides: [
      firestoreProvider.overrideWithValue(db),
      currentUserProvider.overrideWith((ref) => Stream.value(_driver)),
    ]);
    addTearDown(container.dispose);
    container.listen(currentUserProvider, (_, _) {});
    await tester.runAsync(() => container.read(currentUserProvider.future));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: GoRouter(initialLocation: Routes.postTrip, routes: [
          GoRoute(path: Routes.postTrip, builder: (_, _) => PostTripScreen(like: like)),
          GoRoute(path: Routes.home, builder: (_, _) => const Scaffold(body: Text('Home screen'))),
        ]),
      ),
    ));
    await tick(tester);
    expect(find.text('Khalda'), findsOneWidget); // filled in from the earlier trip
    await tester.ensureVisible(find.text('Post trip'));
    await tester.tap(find.text('Post trip'));
    await tick(tester);
    expect(find.text('Home screen'), findsOneWidget);
    expect((await db.collection('trips').get()).docs, hasLength(2));
  });
}
