// Simulated days with several drivers and passengers, on an in-memory Firestore.
// Each test is one story that a user could live through.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dotgo/core/data/areas.dart';
import 'package:dotgo/core/data/spot.dart';
import 'package:dotgo/core/models/app_user.dart';
import 'package:dotgo/core/models/ride_request.dart';
import 'package:dotgo/core/models/trip.dart';
import 'package:dotgo/core/repositories/auth_repository.dart';
import 'package:dotgo/core/repositories/request_repository.dart';
import 'package:dotgo/core/repositories/trip_repository.dart';
import 'package:dotgo/core/services/live_tracker.dart';
import 'package:dotgo/core/services/location_service.dart';
import 'package:dotgo/core/utils/format.dart';
import 'package:dotgo/core/utils/links.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

AppUser person(String uid, String name, {String gender = 'male', bool drives = false}) => AppUser(
      uid: uid,
      fullName: name,
      email: '$uid@test.dev',
      phone: '079000000${uid.substring(1)}',
      gender: gender,
      isDriver: drives,
      activeMode: drives ? 'driver' : 'passenger',
      driver: drives ? {'carModel': 'Car $uid', 'carColor': 'White', 'plateNumber': uid, 'seatCapacity': 4} : null,
    );

final ahmed = person('d1', 'Ahmed', drives: true);
final lina = person('d2', 'Lina', gender: 'female', drives: true);
final yousef = person('d3', 'Yousef', drives: true);
final sara = person('p1', 'Sara', gender: 'female');
final omar = person('p2', 'Omar');
final noor = person('p3', 'Noor', gender: 'female');

final refused = throwsA(isA<AppException>());

class Device extends LocationService {
  Device(this.stream);
  final Stream<GeoFix> stream;
  @override
  Stream<GeoFix> watch() => stream;
}

void main() {
  late FakeFirebaseFirestore db;
  late TripRepository trips;
  late RequestRepository requests;
  DateTime after(Duration d) => DateTime.now().add(d);
  const min = Duration(minutes: 1);

  setUp(() {
    db = FakeFirebaseFirestore();
    trips = TripRepository(db);
    requests = RequestRepository(db);
  });

  Future<Trip> trip(String id) async => Trip.fromDoc(await db.collection('trips').doc(id).get());
  Future<RideRequest> req(Trip t, AppUser who) async =>
      RideRequest.fromDoc(await db.collection('rideRequests').doc('${t.id}_${who.uid}').get());
  Future<List<String>> alerts(AppUser who) async => [
        for (final d in (await db.collection('users').doc(who.uid).collection('notifications').get()).docs)
          d.data()['type'] as String,
      ];

  Future<Trip> post(AppUser driver, String from, String to, Duration leaves,
      {int seats = 3, String gender = 'any', GeoPos? start, GeoPos? end}) async {
    final id = await trips.createTrip(
      driver: driver,
      origin: areaById(from)!,
      dest: areaById(to)!,
      departureTime: after(leaves),
      seats: seats,
      pricePerSeat: 2,
      smokingAllowed: false,
      passengerGender: gender,
      note: '',
      startPoint: start,
      endPoint: end,
    );
    return trip(id);
  }

  /// A trip whose departure time is already behind us.
  Future<Trip> late(Trip t, Duration by) async {
    await db.collection('trips').doc(t.id).update({'departureTime': Timestamp.fromDate(DateTime.now().subtract(by))});
    return trip(t.id);
  }

  Future<void> ride(AppUser who, Trip t, {GeoPos? pickup, String message = ''}) async {
    await requests.sendRequest(me: who, tripId: t.id, pickup: pickup, message: message);
    await requests.accept(await req(t, who));
  }

  group('Several drivers, several passengers', () {
    test('three drivers post and a passenger finds only the one on her route', () async {
      await post(ahmed, 'khalda', 'abdali', min * 60);
      final wanted = await post(lina, 'sports-city', 'abdali', min * 60);
      await post(yousef, 'marka', 'zarqa', min * 60);
      final day = wanted.departureTime;
      final found = await trips.search((originAreaId: 'sports-city', destAreaId: 'abdali', day: day));
      expect(found.map((t) => t.driverName), ['Lina']);
    });

    test('three passengers want two seats: two get in, the third is refused', () async {
      final t = await post(ahmed, 'khalda', 'abdali', min * 60, seats: 2);
      for (final p in [sara, omar, noor]) {
        await requests.sendRequest(me: p, tripId: t.id);
      }
      await requests.accept(await req(t, sara));
      await requests.accept(await req(t, omar));
      await expectLater(requests.accept(await req(t, noor)), refused);
      expect((await trip(t.id)).availableSeats, 0);
    });

    test('two drivers can leave at the same time from the same place', () async {
      await post(ahmed, 'khalda', 'abdali', min * 60);
      await post(yousef, 'khalda', 'abdali', min * 60);
      expect((await db.collection('trips').get()).docs, hasLength(2));
    });

    test('cancelling one trip leaves the other driver\'s passengers alone', () async {
      final a = await post(ahmed, 'khalda', 'abdali', min * 60);
      final b = await post(yousef, 'khalda', 'abdali', min * 60);
      await ride(sara, a);
      await ride(omar, b);
      await trips.cancelTrip(await trip(a.id));
      expect((await req(a, sara)).status, 'CANCELLED');
      expect((await req(b, omar)).status, 'ACCEPTED');
      expect(await alerts(omar), isNot(contains('TRIP_CANCELLED')));
    });

    test('a full day: request, accept, start, live car, end', () async {
      final t = await post(ahmed, 'khalda', 'abdali', min * 20);
      await ride(sara, t);
      await trips.setStatus(await trip(t.id), 'STARTED');
      await trips.updateLive(t.id, 31.98, 35.86);
      expect((await trip(t.id)).hasLive, isTrue);
      await trips.setStatus(await trip(t.id), 'COMPLETED');
      expect(await alerts(sara), ['REQUEST_ACCEPTED', 'TRIP_STARTED', 'TRIP_COMPLETED']);
    });
  });

  group('Clashing times', () {
    test('a driver cannot post two trips at the same time', () async {
      await post(ahmed, 'khalda', 'abdali', min * 60);
      await expectLater(post(ahmed, 'marka', 'zarqa', min * 60), refused);
    });

    test('29 minutes apart is refused, 31 is fine', () async {
      await post(ahmed, 'khalda', 'abdali', min * 60);
      await expectLater(post(ahmed, 'abdali', 'khalda', min * 89), refused);
      await post(ahmed, 'abdali', 'khalda', min * 91);
    });

    test('a cancelled trip frees its time', () async {
      final t = await post(ahmed, 'khalda', 'abdali', min * 60);
      await trips.cancelTrip(t);
      await post(ahmed, 'marka', 'zarqa', min * 60);
    });

    test('a trip cannot be moved onto another one, or into the past', () async {
      final a = await post(ahmed, 'khalda', 'abdali', min * 60);
      final b = await post(ahmed, 'abdali', 'khalda', min * 180);
      await expectLater(trips.updateTrip(b, departureTime: a.departureTime), refused);
      await expectLater(trips.updateTrip(b, departureTime: after(-min)), refused);
      await trips.updateTrip(b, departureTime: b.departureTime.add(min * 10));
    });

    test('a passenger with a confirmed ride cannot book another at that time', () async {
      final a = await post(ahmed, 'khalda', 'abdali', min * 60);
      final b = await post(yousef, 'khalda', 'abdali', min * 70);
      final later = await post(lina, 'abdali', 'khalda', min * 240);
      await ride(sara, a);
      await expectLater(requests.sendRequest(me: sara, tripId: b.id), refused);
      await requests.sendRequest(me: sara, tripId: later.id);
    });

    test('while nothing is confirmed, a passenger may ask two drivers', () async {
      final a = await post(ahmed, 'khalda', 'abdali', min * 60);
      final b = await post(yousef, 'khalda', 'abdali', min * 60);
      await requests.sendRequest(me: sara, tripId: a.id);
      await requests.sendRequest(me: sara, tripId: b.id);
      expect((await db.collection('rideRequests').get()).docs, hasLength(2));
    });
  });

  group('Late, early and forgotten trips', () {
    test('an unanswered request expires when the trip leaves and cannot be accepted', () async {
      final t = await post(ahmed, 'khalda', 'abdali', min * 60);
      await requests.sendRequest(me: sara, tripId: t.id);
      await db.collection('rideRequests').doc('${t.id}_p1').update({
        'trip.departureTime': Timestamp.fromDate(after(-min)),
      });
      await late(t, min);
      final r = await req(t, sara);
      expect(r.isExpired, isTrue);
      expect(r.shownStatus, 'EXPIRED');
      await expectLater(requests.accept(r), refused);
    });

    test('a late driver with passengers keeps the trip, and can still start it', () async {
      var t = await post(ahmed, 'khalda', 'abdali', min * 60);
      await ride(sara, t);
      t = await late(t, min * 10);
      expect(t.isCurrent, isTrue);
      await trips.setStatus(t, 'STARTED');
      expect((await trip(t.id)).status, 'STARTED');
    });

    test('an empty trip is over as soon as its time passes', () async {
      final t = await late(await post(ahmed, 'khalda', 'abdali', min * 60), min);
      expect(t.isCurrent, isFalse);
      expect(t.shownStatus, 'EXPIRED');
    });

    test('a booked trip that never started is over after two hours', () async {
      var t = await post(ahmed, 'khalda', 'abdali', min * 60);
      await ride(sara, t);
      t = await late(t, min * 121);
      expect(t.shownStatus, 'EXPIRED');
    });

    test('a trip cannot be started a day early', () async {
      final t = await post(ahmed, 'khalda', 'abdali', const Duration(days: 1));
      expect(t.canStart, isFalse);
      await expectLater(trips.setStatus(t, 'STARTED'), refused);
    });

    test('moving the time tells every confirmed passenger, and nobody else', () async {
      final t = await post(ahmed, 'khalda', 'abdali', min * 90);
      await ride(sara, t);
      await requests.sendRequest(me: omar, tripId: t.id);
      final booked = await trip(t.id);
      await trips.updateTrip(booked, departureTime: booked.departureTime.add(min * 15));
      expect(await alerts(sara), contains('TRIP_CHANGED'));
      expect(await alerts(omar), isEmpty);
    });
  });

  group('Real positions', () {
    const sportsCity = (lat: 31.9862, lng: 35.9012); // a street, not the centre of the area

    test('my GPS position becomes an exact spot in the right area', () {
      final s = Spot.at(sportsCity.lat, sportsCity.lng);
      expect(s.area.id, 'sports-city');
      expect(s.exact, isTrue);
      expect(s.point, sportsCity);
    });

    test('an area from the list has no exact point', () {
      final s = Spot.area(areaById('khalda')!);
      expect(s.exact, isFalse);
      expect(s.point, isNull);
    });

    test('a position in Aqaba is refused, not matched to the nearest Amman area', () {
      expect(() => Spot.at(29.53, 35.00), refused);
    });

    test('a trip keeps the exact meeting point and is still found by area', () async {
      final t = await post(ahmed, 'sports-city', 'abdali', min * 60, start: sportsCity);
      expect(t.startPoint, sportsCity);
      expect(t.endPoint, isNull);
      expect(startOf(t), sportsCity);
      final found = await trips.search((originAreaId: 'sports-city', destAreaId: 'abdali', day: t.departureTime));
      expect(found.single.id, t.id);
    });

    test('an old trip without a pinned point starts at the centre of its area', () async {
      final t = await post(ahmed, 'khalda', 'abdali', min * 60);
      expect(startOf(t), (lat: areaById('khalda')!.lat, lng: areaById('khalda')!.lng));
    });

    test('nearby measures to the meeting point, not to the centre of the area', () async {
      await post(ahmed, 'sports-city', 'abdali', min * 60, start: sportsCity);
      final near = await trips.nearby((lat: sportsCity.lat, lng: sportsCity.lng, radiusKm: 1));
      expect(near.single.distanceKm, lessThan(0.01));
    });

    test('with no exact match, search offers trips close to both ends', () async {
      final close = await post(ahmed, 'sweifieh', 'abdali', min * 60);
      await post(yousef, 'zarqa', 'abdali', min * 60); // starts too far away
      await post(lina, 'sweifieh', 'zarqa', min * 60); // ends too far away
      final from = Spot.area(areaById('7th-circle')!), to = Spot.area(areaById('shmeisani')!);
      final found = await trips.searchAround(from: from.pos, to: to.pos, day: close.departureTime);
      expect(found.map((n) => n.trip.id), [close.id]);
    });

    test('the driver gets the passenger\'s own pickup point and message', () async {
      final t = await post(ahmed, 'sports-city', 'abdali', min * 60);
      await ride(sara, t, pickup: sportsCity, message: ' Blue gate ');
      final r = await req(t, sara);
      expect(r.pickup, sportsCity);
      expect(r.message, 'Blue gate');
    });

    test('the car\'s last position is deleted when the trip ends', () async {
      final t = await post(ahmed, 'khalda', 'abdali', min * 20);
      await trips.setStatus(t, 'STARTED');
      await trips.updateLive(t.id, 31.98, 35.86);
      await trips.setStatus(await trip(t.id), 'COMPLETED');
      final done = await trip(t.id);
      expect(done.status, 'COMPLETED');
      expect(done.hasLive, isFalse);
    });

    test('the rough time to a pickup grows with the distance', () {
      expect(roughMinutes(0.05), 1);
      expect(roughMinutes(5), 13);
    });
  });

  group('Live sharing by the driver', () {
    ProviderContainer app(Stream<GeoFix> gps) {
      final c = ProviderContainer(overrides: [
        firestoreProvider.overrideWithValue(db),
        locationServiceProvider.overrideWithValue(Device(gps)),
        myTripsProvider.overrideWith((ref) => db
            .collection('trips')
            .where('driverId', isEqualTo: 'd1')
            .snapshots()
            .map((s) => s.docs.map(Trip.fromDoc).toList())),
      ]);
      addTearDown(c.dispose);
      c.listen(liveSharingProvider, (_, _) {});
      return c;
    }

    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 60));

    test('starts with the trip, on any screen, and stops when it ends', () async {
      final gps = StreamController<GeoFix>.broadcast();
      final t = await post(ahmed, 'khalda', 'abdali', min * 20);
      app(gps.stream);
      await settle();
      expect(gps.hasListener, isFalse);

      await trips.setStatus(t, 'STARTED');
      await settle();
      expect(gps.hasListener, isTrue);
      gps.add((lat: 31.97, lng: 35.88, accuracy: 8));
      await settle();
      expect((await trip(t.id)).liveLat, 31.97);

      await trips.setStatus(await trip(t.id), 'COMPLETED');
      await settle();
      expect(gps.hasListener, isFalse);
    });

    test('sends at most one position every five seconds', () async {
      final gps = StreamController<GeoFix>.broadcast();
      final t = await post(ahmed, 'khalda', 'abdali', min * 20);
      await trips.setStatus(t, 'STARTED');
      app(gps.stream);
      await settle();
      gps
        ..add((lat: 31.97, lng: 35.88, accuracy: 8))
        ..add((lat: 31.99, lng: 35.90, accuracy: 8));
      await settle();
      expect((await trip(t.id)).liveLat, 31.97);
    });

    test('without permission the driver is told why passengers can\'t see the car', () async {
      final t = await post(ahmed, 'khalda', 'abdali', min * 20);
      await trips.setStatus(t, 'STARTED');
      final c = app(Stream.error(AppException('Location permission is off.')));
      await settle();
      expect(c.read(liveSharingProvider), contains('permission is off'));
    });
  });

  group('Calls, messages and labels', () {
    test('a Jordanian number works for calls and WhatsApp', () {
      expect(internationalPhone('0790000001'), '962790000001');
      expect(internationalPhone('+962 79 000 0001'), '962790000001');
      expect(internationalPhone('00962790000001'), '962790000001');
      expect(whatsAppUri('0790000001', 'Hi there').toString(), startsWith('https://wa.me/962790000001?text=Hi'));
    });

    test('directions open at the exact point', () {
      expect(directionsUri((lat: 31.9, lng: 35.8)).queryParameters['destination'], '31.9,35.8');
    });

    test('the text for the family names the driver, the car and the route', () async {
      final text = shareText(await post(ahmed, 'khalda', 'abdali', min * 60));
      expect(text, allOf(contains('Ahmed'), contains('Car d1'), contains('Khalda to Abdali')));
    });

    test('time left reads naturally', () {
      expect(fmtIn(after(min * 25 + const Duration(seconds: 5))), 'in 25 min');
      expect(fmtIn(after(min * 185)), 'in 3 h');
      expect(fmtIn(after(-min)), 'now');
    });
  });
}
