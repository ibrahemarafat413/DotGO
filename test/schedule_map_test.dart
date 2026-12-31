// The trips table, the trips map and the bundled road routes.
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dotgo/core/data/areas.dart';
import 'package:dotgo/core/data/road_routes.dart';
import 'package:dotgo/core/models/app_user.dart';
import 'package:dotgo/core/models/trip.dart';
import 'package:dotgo/core/repositories/auth_repository.dart';
import 'package:dotgo/core/repositories/trip_repository.dart';
import 'package:dotgo/core/services/location_service.dart';
import 'package:dotgo/features/map/map_screen.dart';
import 'package:dotgo/features/schedule/schedule_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _sara = AppUser(uid: 'p1', fullName: 'Sara', email: '', phone: '', gender: 'female');

Future<Trip> _trip(String id, String driver, String from, String to, Duration after,
    {double price = 1, int left = 3, String gender = 'any'}) async {
  final doc = FakeFirebaseFirestore().collection('trips').doc(id);
  await doc.set({
    'driverId': 'd-$id',
    'driver': {'name': driver, 'gender': 'male', 'carModel': 'Kia'},
    'originAreaId': from,
    'originName': areaById(from)!.name,
    'destAreaId': to,
    'destName': areaById(to)!.name,
    'departureTime': Timestamp.fromDate(DateTime.now().add(after)),
    'totalSeats': 3,
    'availableSeats': left,
    'pricePerSeat': price,
    'passengerGender': gender,
    'status': 'ACTIVE',
  });
  return Trip.fromDoc(await doc.get());
}

void main() {
  late List<Trip> trips;

  setUp(() async {
    trips = [
      await _trip('a', 'Driver A', 'asu', 'abdali', const Duration(minutes: 1), price: 3),
      await _trip('b', 'Driver B', 'khalda', 'abdali', const Duration(days: 2), price: 1, left: 0),
      await _trip('c', 'Driver C', 'marka', 'abdali', const Duration(days: 3), price: 2, gender: 'male'),
    ];
  });

  Future<void> open(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1800, 3000); // the test font is wider than a real one
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentUserProvider.overrideWith((ref) => Stream.value(_sara)),
        upcomingTripsProvider.overrideWith((ref) => Stream.value(trips)),
      ],
      child: MaterialApp(home: screen),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }

  double y(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy;

  testWidgets('the table lists trips by time, marks full ones and hides men-only trips from Sara', (tester) async {
    await open(tester, const ScheduleScreen());
    expect(y(tester, 'Driver A') < y(tester, 'Driver B'), isTrue);
    expect(find.text('Full'), findsOneWidget);
    expect(find.text('Driver C'), findsNothing);
  });

  testWidgets('tapping Price sorts by price, and again reverses it', (tester) async {
    await open(tester, const ScheduleScreen());
    await tester.tap(find.text('Price'));
    await tester.pump();
    expect(y(tester, 'Driver B') < y(tester, 'Driver A'), isTrue);
    await tester.tap(find.text('Price'));
    await tester.pump();
    expect(y(tester, 'Driver A') < y(tester, 'Driver B'), isTrue);
  });

  testWidgets('a day with no trips says so', (tester) async {
    await open(tester, const ScheduleScreen());
    final empty = DateTime.now().add(const Duration(days: 5));
    await tester.tap(find.text('${empty.day}'));
    await tester.pump();
    expect(find.textContaining('No trips match'), findsOneWidget);
  });

  testWidgets('tapping an area on the map lists only its trips', (tester) async {
    await open(tester, const MapScreen());
    expect(find.text('2 trips from 2 areas'), findsOneWidget);
    await tester.tap(find.text('1').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('1 trip from'), findsOneWidget);
  });

  test('every pair of areas has a road route that starts and ends at the right place', () {
    final raw = jsonDecode(File('assets/data/road_routes.json').readAsStringSync()) as Map<String, dynamic>;
    final roads = RoadRoutes(raw);
    for (final a in kAreas) {
      for (final b in kAreas) {
        if (a == b) continue;
        final r = roads.between(a.id, b.id);
        expect(r, isNotNull, reason: '${a.id} to ${b.id}');
        // The road starts at the closest street, not at the exact centre point.
        expect(distanceKm(a.lat, a.lng, r!.points.first.latitude, r.points.first.longitude), lessThan(1));
        expect(distanceKm(b.lat, b.lng, r.points.last.latitude, r.points.last.longitude), lessThan(1));
        expect(r.km, greaterThanOrEqualTo(distanceKm(a.lat, a.lng, b.lat, b.lng) - 1));
      }
    }
  });
}
