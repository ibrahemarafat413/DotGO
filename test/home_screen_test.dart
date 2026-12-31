// The passenger home: a ride is listed until its trip ends, not until the clock passes.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dotgo/core/models/app_user.dart';
import 'package:dotgo/core/models/ride_request.dart';
import 'package:dotgo/core/repositories/auth_repository.dart';
import 'package:dotgo/core/repositories/notification_repository.dart';
import 'package:dotgo/core/repositories/request_repository.dart';
import 'package:dotgo/core/repositories/trip_repository.dart';
import 'package:dotgo/features/home/home_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _sara = AppUser(uid: 'p1', fullName: 'Sara', email: '', phone: '', gender: 'female');

void main() {
  Future<void> open(WidgetTester tester, String tripStatus, Duration departure) async {
    tester.view.physicalSize = const Size(1800, 3600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final db = FakeFirebaseFirestore();
    final when = Timestamp.fromDate(DateTime.now().add(departure));
    await db.collection('trips').doc('t1').set({'driverId': 'd1', 'departureTime': when, 'status': tripStatus});
    final ref = db.collection('rideRequests').doc('t1_p1');
    await ref.set({
      'tripId': 't1',
      'passengerId': 'p1',
      'status': 'ACCEPTED',
      'trip': {'driverName': 'Ahmed', 'originName': 'Khalda', 'destName': 'Abdali', 'departureTime': when},
    });
    final request = RideRequest.fromDoc(await ref.get());
    await tester.pumpWidget(ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        currentUserProvider.overrideWith((ref) => Stream.value(_sara)),
        unreadCountProvider.overrideWithValue(0),
        myRequestsProvider.overrideWith((ref) => Stream.value([request])),
        upcomingTripsProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: const MaterialApp(home: PassengerHomeScreen()),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a completed trip leaves the home screen even before its departure time', (tester) async {
    await open(tester, 'COMPLETED', const Duration(hours: 1));
    expect(find.text('With Ahmed'), findsNothing);
  });

  testWidgets('a started trip stays on the home screen after its departure time', (tester) async {
    await open(tester, 'STARTED', const Duration(minutes: -20));
    expect(find.text('With Ahmed'), findsOneWidget);
    expect(find.text('On the way'), findsOneWidget);
  });
}
