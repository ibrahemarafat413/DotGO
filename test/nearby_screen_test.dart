// The "Drivers near me" screen, with a fixed position and an in-memory Firestore.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dotgo/core/models/app_user.dart';
import 'package:dotgo/core/repositories/auth_repository.dart';
import 'package:dotgo/core/services/location_service.dart';
import 'package:dotgo/core/utils/format.dart';
import 'package:dotgo/features/search/nearby_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fixed extends LocationService {
  const _Fixed(this.pos);
  final GeoPos? pos;
  @override
  Future<GeoPos> current() async => pos ?? (throw AppException('Location permission is off.'));
}

const _me = AppUser(uid: 'p1', fullName: 'Sara', email: '', phone: '', gender: 'female');

void main() {
  Future<void> open(WidgetTester tester, GeoPos? pos) async {
    tester.view.physicalSize = const Size(1800, 3000); // the test font is wider than a real one
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final db = FakeFirebaseFirestore();
    for (final (id, name, area) in [('a', 'Near Driver', 'university-st'), ('b', 'Far Driver', 'zarqa')]) {
      await db.collection('trips').doc(id).set({
        'driverId': id,
        'driver': {'name': name, 'gender': 'male'},
        'originAreaId': area,
        'originName': area,
        'destAreaId': 'abdali',
        'destName': 'Abdali',
        'departureTime': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 5))),
        'totalSeats': 3,
        'availableSeats': 3,
        'pricePerSeat': 1,
        'status': 'ACTIVE',
      });
    }
    await tester.pumpWidget(ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        locationServiceProvider.overrideWithValue(_Fixed(pos)),
        currentUserProvider.overrideWith((ref) => Stream.value(_me)),
      ],
      child: const MaterialApp(home: NearbyScreen()),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('shows the driver in my area and hides the far one', (tester) async {
    await open(tester, (lat: 32.0140, lng: 35.8730));
    expect(find.byTooltip('Zoom in'), findsOneWidget);
    expect(find.text('University St. · exact point'), findsOneWidget);
    expect(find.text('Near Driver'), findsOneWidget);
    expect(find.textContaining('In your area'), findsOneWidget);
    expect(find.text('Far Driver'), findsNothing);
  });

  testWidgets('without permission it explains and lets me choose an area', (tester) async {
    await open(tester, null);
    expect(find.text('Location permission is off.'), findsOneWidget);
    expect(find.text('Choose area'), findsOneWidget);
  });
}
