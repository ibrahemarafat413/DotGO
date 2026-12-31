// Logic tests for the core loop, run against an in-memory Firestore.
// Security rules are NOT exercised here; those are tested against the real project.
import 'package:dotgo/core/data/areas.dart';
import 'package:dotgo/core/models/app_user.dart';
import 'package:dotgo/core/models/ride_request.dart';
import 'package:dotgo/core/models/trip.dart';
import 'package:dotgo/core/repositories/rating_repository.dart';
import 'package:dotgo/core/repositories/request_repository.dart';
import 'package:dotgo/core/repositories/trip_repository.dart';
import 'package:dotgo/core/services/location_service.dart';
import 'package:dotgo/core/utils/format.dart';
import 'package:dotgo/features/search/results_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

const driver = AppUser(
  uid: 'd1',
  fullName: 'Ahmed Khalil',
  email: 'a@x.com',
  phone: '0790000001',
  gender: 'male',
  isDriver: true,
  activeMode: 'driver',
  driver: {'carModel': 'Toyota Corolla', 'carColor': 'White', 'plateNumber': 'JO-4521', 'seatCapacity': 4},
);
const sara = AppUser(uid: 'p1', fullName: 'Sara Mohammed', email: 's@x.com', phone: '0790000002', gender: 'female');
const omar = AppUser(uid: 'p2', fullName: 'Omar Tarawneh', email: 'o@x.com', phone: '0790000003', gender: 'male');

void main() {
  late FakeFirebaseFirestore db;
  late TripRepository trips;
  late RequestRepository requests;
  final from = areaById('university-st')!;
  final to = areaById('abdali')!;
  final tomorrow = DateTime.now().add(const Duration(days: 1));

  // Each trip leaves an hour after the one before: a driver can't be in two cars.
  var posted = 0;
  Future<Trip> post({int seats = 2, String passengerGender = 'any', DateTime? at}) async {
    final id = await trips.createTrip(
      driver: driver,
      origin: from,
      dest: to,
      departureTime: at ?? tomorrow.add(Duration(hours: posted++)),
      seats: seats,
      pricePerSeat: 2.5,
      smokingAllowed: false,
      passengerGender: passengerGender,
      note: '',
    );
    return Trip.fromDoc(await db.collection('trips').doc(id).get());
  }

  Future<Trip> reloadTrip(String id) async => Trip.fromDoc(await db.collection('trips').doc(id).get());
  Future<RideRequest> req(String tripId, String uid) async =>
      RideRequest.fromDoc(await db.collection('rideRequests').doc('${tripId}_$uid').get());
  Future<int> alerts(String uid) async =>
      (await db.collection('users').doc(uid).collection('notifications').get()).docs.length;

  setUp(() {
    posted = 0;
    db = FakeFirebaseFirestore();
    trips = TripRepository(db);
    requests = RequestRepository(db);
  });

  test('posting a trip stores the fields the rules expect', () async {
    final trip = await post(seats: 3);
    expect(trip.status, 'ACTIVE');
    expect(trip.totalSeats, 3);
    expect(trip.availableSeats, 3);
    expect(trip.driverName, 'Ahmed Khalil');
    expect(trip.originAreaId, 'university-st');
  });

  test('a trip in the past or with the same origin and destination is refused', () async {
    expect(
      () => trips.createTrip(
          driver: driver, origin: from, dest: from, departureTime: tomorrow, seats: 1,
          pricePerSeat: 1, smokingAllowed: false, passengerGender: 'any', note: ''),
      throwsA(isA<AppException>()),
    );
    expect(
      () => trips.createTrip(
          driver: driver, origin: from, dest: to, departureTime: DateTime.now().subtract(const Duration(hours: 1)),
          seats: 1, pricePerSeat: 1, smokingAllowed: false, passengerGender: 'any', note: ''),
      throwsA(isA<AppException>()),
    );
  });

  test('search finds the trip by area and day', () async {
    final trip = await post();
    final day = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    final found = await trips.search((originAreaId: from.id, destAreaId: to.id, day: day));
    expect(found.map((t) => t.id), [trip.id]);
    final other = await trips.search((originAreaId: to.id, destAreaId: from.id, day: day));
    expect(other, isEmpty);
  });

  test('request -> accept takes one seat and notifies both sides', () async {
    final trip = await post(seats: 2);
    await requests.sendRequest(me: sara, tripId: trip.id);
    expect((await req(trip.id, 'p1')).status, 'PENDING');
    expect(await alerts('d1'), 1);

    await requests.accept(await req(trip.id, 'p1'));
    expect((await req(trip.id, 'p1')).status, 'ACCEPTED');
    expect((await reloadTrip(trip.id)).availableSeats, 1);
    expect(await alerts('p1'), 1);
  });

  test('the last seat can only be accepted once', () async {
    final trip = await post(seats: 1);
    await requests.sendRequest(me: sara, tripId: trip.id);
    await requests.sendRequest(me: omar, tripId: trip.id);
    await requests.accept(await req(trip.id, 'p1'));
    await expectLater(requests.accept(await req(trip.id, 'p2')), throwsA(isA<AppException>()));
    expect((await reloadTrip(trip.id)).availableSeats, 0);
    expect((await req(trip.id, 'p2')).status, 'PENDING');
  });

  test('a full trip, your own trip, or a gender mismatch cannot be requested', () async {
    final full = await post(seats: 1);
    await requests.sendRequest(me: sara, tripId: full.id);
    await requests.accept(await req(full.id, 'p1'));
    await expectLater(requests.sendRequest(me: omar, tripId: full.id), throwsA(isA<AppException>()));

    final mine = await post();
    await expectLater(requests.sendRequest(me: driver, tripId: mine.id), throwsA(isA<AppException>()));

    final femaleOnly = await post(passengerGender: 'female');
    await expectLater(requests.sendRequest(me: omar, tripId: femaleOnly.id), throwsA(isA<AppException>()));
    await requests.sendRequest(me: sara, tripId: femaleOnly.id);
  });

  test('reject and passenger cancel set the status and leave seats alone', () async {
    final trip = await post(seats: 2);
    await requests.sendRequest(me: sara, tripId: trip.id);
    await requests.sendRequest(me: omar, tripId: trip.id);
    await requests.reject(await req(trip.id, 'p1'), reason: 'Car is full of luggage');
    await requests.cancel(await req(trip.id, 'p2'));
    expect((await req(trip.id, 'p1')).status, 'REJECTED');
    expect((await req(trip.id, 'p1')).rejectReason, 'Car is full of luggage');
    expect((await req(trip.id, 'p2')).status, 'CANCELLED');
    expect((await reloadTrip(trip.id)).availableSeats, 2);
    // An accepted request can no longer be cancelled by the passenger.
    final trip2 = await post();
    await requests.sendRequest(me: sara, tripId: trip2.id);
    await requests.accept(await req(trip2.id, 'p1'));
    final accepted = await req(trip2.id, 'p1');
    expect(() => requests.cancel(accepted), throwsA(isA<AppException>()));
  });

  test('cancelling a trip cancels its pending and accepted requests and notifies passengers', () async {
    final trip = await post(seats: 2);
    await requests.sendRequest(me: sara, tripId: trip.id);
    await requests.sendRequest(me: omar, tripId: trip.id);
    await requests.accept(await req(trip.id, 'p1'));
    await trips.cancelTrip(await reloadTrip(trip.id));
    expect((await reloadTrip(trip.id)).status, 'CANCELLED');
    expect((await req(trip.id, 'p1')).status, 'CANCELLED');
    expect((await req(trip.id, 'p2')).status, 'CANCELLED');
    expect(await alerts('p1'), 2); // accepted + trip cancelled
    expect(await alerts('p2'), 1);
  });

  test('editing is limited once a passenger is accepted', () async {
    final trip = await post(seats: 2);
    await requests.sendRequest(me: sara, tripId: trip.id);
    await requests.accept(await req(trip.id, 'p1'));
    final locked = await reloadTrip(trip.id);
    expect(() => trips.updateTrip(locked, pricePerSeat: 9), throwsA(isA<AppException>()));
    expect(() => trips.updateTrip(locked, departureTime: locked.departureTime.add(const Duration(hours: 2))),
        throwsA(isA<AppException>()));
    await trips.updateTrip(locked, departureTime: locked.departureTime.add(const Duration(minutes: 20)), note: 'Running late');
    expect((await reloadTrip(trip.id)).note, 'Running late');
  });

  test('search filter hides full trips, own trips and gender mismatches', () async {
    final open = await post();
    final femaleOnly = await post(passengerGender: 'female');
    final all = [open, femaleOnly];
    expect(filterTripsFor(omar, all).map((t) => t.id), [open.id]);
    expect(filterTripsFor(sara, all).length, 2);
    expect(filterTripsFor(driver, all), isEmpty);
    const saraFemaleDrivers = AppUser(
        uid: 'p1', fullName: 'Sara', email: '', phone: '', gender: 'female', preferences: {'rideWithGender': 'female'});
    expect(filterTripsFor(saraFemaleDrivers, all), isEmpty); // driver is male
  });

  final soon = DateTime.now().add(const Duration(minutes: 30));

  test('starting and completing a trip alerts accepted passengers only', () async {
    final trip = await post(seats: 2, at: soon);
    await requests.sendRequest(me: sara, tripId: trip.id);
    await requests.sendRequest(me: omar, tripId: trip.id);
    await requests.accept(await req(trip.id, 'p1'));
    await trips.setStatus(await reloadTrip(trip.id), 'STARTED');
    expect((await reloadTrip(trip.id)).status, 'STARTED');
    expect(await alerts('p1'), 2); // accepted + started
    expect(await alerts('p2'), 0); // still pending, not told
    await trips.updateLive(trip.id, 31.99, 35.87);
    final live = await reloadTrip(trip.id);
    expect(live.hasLive, isTrue);
    expect(live.liveLat, 31.99);
    await trips.setStatus(live, 'COMPLETED');
    expect(await alerts('p1'), 3);
  });

  test('a passenger rates a completed trip once, with 1 to 5 stars', () async {
    final ratings = RatingRepository(db);
    final trip = await post(at: soon);
    expect(() => ratings.rate(trip: trip, passengerId: 'p1', stars: 5), throwsA(isA<AppException>())); // not completed
    await trips.setStatus(trip, 'STARTED');
    await trips.setStatus(await reloadTrip(trip.id), 'COMPLETED');
    final done = await reloadTrip(trip.id);
    expect(() => ratings.rate(trip: done, passengerId: 'p1', stars: 6), throwsA(isA<AppException>()));
    await ratings.rate(trip: done, passengerId: 'p1', stars: 4, comment: ' Smooth ride ');
    final doc = await db.collection('ratings').doc('${trip.id}_p1').get();
    expect(doc.data()!['stars'], 4);
    expect(doc.data()!['comment'], 'Smooth ride');
    expect(doc.data()!['driverId'], 'd1');
    expect(() => ratings.rate(trip: done, passengerId: 'p1', stars: 1), throwsA(isA<AppException>()));
  });

  test('nearest area and distance match the Amman map', () {
    expect(nearestArea(31.9850, 35.8990).id, 'sports-city');
    expect(nearestArea(32.0140, 35.8730).id, 'university-st');
    final zarqa = areaById('zarqa')!;
    expect(distanceKm(to.lat, to.lng, zarqa.lat, zarqa.lng), closeTo(20.7, 0.5));
  });

  test('nearby lists my own area first, then the closest, inside the radius', () async {
    Future<String> postFrom(String area) => trips.createTrip(
        driver: driver, origin: areaById(area)!, dest: areaById('airport-rd')!,
        departureTime: tomorrow.add(Duration(hours: posted++)),
        seats: 2, pricePerSeat: 1, smokingAllowed: false, passengerGender: 'any', note: '');
    final zarqa = await postFrom('zarqa');
    final jubeiha = await postFrom('jubeiha');
    final university = await postFrom('university-st');
    final cancelled = await postFrom('university-st');
    await trips.cancelTrip(await reloadTrip(cancelled));

    final near = await trips.nearby((lat: 32.0140, lng: 35.8730, radiusKm: 5));
    expect(near.map((n) => n.trip.id), [university, jubeiha]);
    expect(near.map((n) => n.sameArea), [true, false]);
    expect(near.first.distanceKm, lessThan(0.1));

    final wide = await trips.nearby((lat: 32.0140, lng: 35.8730, radiusKm: 30));
    expect(wide.last.trip.id, zarqa);
  });
}
