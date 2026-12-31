import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/areas.dart';
import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/trip.dart';
import '../services/location_service.dart';
import '../utils/format.dart';
import 'auth_repository.dart';

final tripRepositoryProvider = Provider<TripRepository>(
  (ref) => TripRepository(ref.watch(firestoreProvider)),
);

/// All trips posted by the signed-in driver, newest departure first.
final myTripsProvider = StreamProvider<List<Trip>>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(firestoreProvider)
      .collection('trips')
      .where('driverId', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(Trip.fromDoc).toList()..sort((a, b) => b.departureTime.compareTo(a.departureTime)));
});

/// Every trip leaving in the next 7 days, live and earliest first.
/// Feeds the trips table and the map. A range on one field, so no index.
final upcomingTripsProvider = StreamProvider<List<Trip>>((ref) {
  if (ref.watch(authStateProvider).value == null) return Stream.value(const []);
  final now = DateTime.now();
  final end = DateTime(now.year, now.month, now.day + 7);
  return ref
      .watch(firestoreProvider)
      .collection('trips')
      .where('departureTime', isGreaterThan: Timestamp.fromDate(now))
      .where('departureTime', isLessThan: Timestamp.fromDate(end))
      .snapshots()
      .map((s) => s.docs.map(Trip.fromDoc).where((t) => t.isActive).toList()
        ..sort((a, b) => a.departureTime.compareTo(b.departureTime)));
});

/// One trip, live (seat count updates in real time).
final tripProvider = StreamProvider.autoDispose.family<Trip?, String>((ref, tripId) {
  return ref
      .watch(firestoreProvider)
      .collection('trips')
      .doc(tripId)
      .snapshots()
      .map((doc) => doc.exists ? Trip.fromDoc(doc) : null);
});

/// Search key: (originAreaId, destAreaId, day).
typedef TripSearch = ({String originAreaId, String destAreaId, DateTime day});

final tripSearchProvider = FutureProvider.autoDispose.family<List<Trip>, TripSearch>((ref, q) {
  return ref.watch(tripRepositoryProvider).search(q);
});

/// A driver's trip and how far its starting area is from the user.
typedef NearbyTrip = ({Trip trip, double distanceKm, bool sameArea});

/// Nearby key: the user's position and the search radius.
typedef NearbyQuery = ({double lat, double lng, double radiusKm});

final nearbyTripsProvider = FutureProvider.autoDispose.family<List<NearbyTrip>, NearbyQuery>((ref, q) {
  return ref.watch(tripRepositoryProvider).nearby(q);
});

class TripRepository {
  TripRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _trips => _db.collection('trips');

  Future<String> createTrip({
    required AppUser driver,
    required Area origin,
    required Area dest,
    required DateTime departureTime,
    required int seats,
    required double pricePerSeat,
    required bool smokingAllowed,
    required String passengerGender,
    required String note,
  }) async {
    if (!driver.isDriver) throw AppException('Set up your vehicle first.');
    if (origin.id == dest.id) throw AppException('Origin and destination must be different.');
    if (!departureTime.isAfter(DateTime.now())) throw AppException('Departure time must be in the future.');
    final car = driver.driver ?? const {};
    final ref = _trips.doc();
    await ref.set({
      'driverId': driver.uid,
      'driver': {
        'name': driver.fullName,
        'gender': driver.gender,
        'ratingAvg': driver.ratingAvg,
        'ratingCount': driver.ratingCount,
        'carModel': car['carModel'],
        'carColor': car['carColor'],
        'plateNumber': car['plateNumber'],
        'hasAC': car['hasAC'] ?? false,
      },
      'originAreaId': origin.id,
      'originName': origin.name,
      'originLatLng': GeoPoint(origin.lat, origin.lng),
      'destAreaId': dest.id,
      'destName': dest.name,
      'destLatLng': GeoPoint(dest.lat, dest.lng),
      'departureTime': Timestamp.fromDate(departureTime),
      'totalSeats': seats,
      'availableSeats': seats,
      'pricePerSeat': pricePerSeat,
      'smokingAllowed': smokingAllowed,
      'passengerGender': passengerGender,
      'note': note.trim(),
      'status': 'ACTIVE',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Active trips between two areas on one day, earliest first.
  Future<List<Trip>> search(TripSearch q) async {
    final now = DateTime.now();
    final dayStart = DateTime(q.day.year, q.day.month, q.day.day);
    final start = dayStart.isBefore(now) ? now : dayStart;
    final end = dayStart.add(const Duration(days: 1));
    if (!end.isAfter(start)) return const [];
    final snap = await _trips
        .where('originAreaId', isEqualTo: q.originAreaId)
        .where('destAreaId', isEqualTo: q.destAreaId)
        .where('status', isEqualTo: 'ACTIVE')
        .get();
    // The day window and ordering are applied here, so the query needs no
    // composite index in Firestore.
    return snap.docs
        .map(Trip.fromDoc)
        .where((t) => !t.departureTime.isBefore(start) && t.departureTime.isBefore(end))
        .toList()
      ..sort((a, b) => a.departureTime.compareTo(b.departureTime));
  }

  /// Nearby API: drivers leaving in the next 7 days from around the user.
  /// The user's own area comes first, then the closest, then the earliest.
  /// Distance is measured to the centre of the trip's starting area, because
  /// trips store an area and not the driver's home position.
  Future<List<NearbyTrip>> nearby(NearbyQuery q) async {
    final now = DateTime.now();
    // A range on one field only, so no composite index is needed.
    final snap = await _trips
        .where('departureTime', isGreaterThan: Timestamp.fromDate(now))
        .where('departureTime', isLessThan: Timestamp.fromDate(now.add(const Duration(days: 7))))
        .get();
    final myArea = nearestArea(q.lat, q.lng);
    final found = <NearbyTrip>[];
    for (final trip in snap.docs.map(Trip.fromDoc)) {
      final origin = areaById(trip.originAreaId);
      if (!trip.isActive || origin == null) continue;
      final km = distanceKm(q.lat, q.lng, origin.lat, origin.lng);
      if (km > q.radiusKm) continue;
      found.add((trip: trip, distanceKm: km, sameArea: origin.id == myArea.id));
    }
    return found
      ..sort((a, b) {
        if (a.sameArea != b.sameArea) return a.sameArea ? -1 : 1;
        final byDistance = a.distanceKm.compareTo(b.distanceKm);
        return byDistance != 0 ? byDistance : a.trip.departureTime.compareTo(b.trip.departureTime);
      });
  }

  /// Use Case 4. Once a seat is taken the rules allow only the note and a
  /// departure shift of 30 minutes or less.
  Future<void> updateTrip(Trip trip, {DateTime? departureTime, double? pricePerSeat, String? note}) {
    final locked = trip.takenSeats > 0;
    if (locked && pricePerSeat != null && pricePerSeat != trip.pricePerSeat) {
      throw AppException('The price is locked once a passenger is accepted.');
    }
    if (locked && departureTime != null && departureTime.difference(trip.departureTime).inMinutes.abs() > 30) {
      throw AppException('With accepted passengers you can move the time by 30 minutes at most.');
    }
    return _trips.doc(trip.id).update({
      if (departureTime != null) 'departureTime': Timestamp.fromDate(departureTime),
      if (!locked && pricePerSeat != null) 'pricePerSeat': pricePerSeat,
      if (note != null) 'note': note.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Cancels the trip and every pending or accepted request on it, in one batch,
  /// and notifies each affected passenger.
  Future<void> cancelTrip(Trip trip) async {
    final reqs = await _db
        .collection('rideRequests')
        .where('driverId', isEqualTo: trip.driverId)
        .where('tripId', isEqualTo: trip.id)
        .get();
    final batch = _db.batch();
    batch.update(_trips.doc(trip.id), {'status': 'CANCELLED', 'updatedAt': FieldValue.serverTimestamp()});
    for (final doc in reqs.docs) {
      final status = doc.data()['status'];
      if (status != 'PENDING' && status != 'ACCEPTED') continue;
      batch.update(doc.reference, {'status': 'CANCELLED', 'respondedAt': FieldValue.serverTimestamp()});
      final passengerId = doc.data()['passengerId'] as String;
      batch.set(
        _db.collection('users').doc(passengerId).collection('notifications').doc(),
        AppNotification.build(
          type: 'TRIP_CANCELLED',
          title: 'Trip cancelled',
          body: '${trip.driverName} cancelled ${trip.originName} → ${trip.destName} (${fmtDayTime(trip.departureTime)}).',
          senderId: trip.driverId,
          tripId: trip.id,
          requestId: doc.id,
        ),
      );
    }
    await batch.commit();
  }

  /// Starts or completes the trip and tells every accepted passenger.
  Future<void> setStatus(Trip trip, String status) async {
    final reqs = await _db
        .collection('rideRequests')
        .where('driverId', isEqualTo: trip.driverId)
        .where('tripId', isEqualTo: trip.id)
        .get();
    final route = '${trip.originName} → ${trip.destName}';
    final batch = _db.batch();
    batch.update(_trips.doc(trip.id), {'status': status, 'updatedAt': FieldValue.serverTimestamp()});
    for (final doc in reqs.docs) {
      if (doc.data()['status'] != 'ACCEPTED') continue;
      final passengerId = doc.data()['passengerId'] as String;
      batch.set(
        _db.collection('users').doc(passengerId).collection('notifications').doc(),
        AppNotification.build(
          type: status == 'STARTED' ? 'TRIP_STARTED' : 'TRIP_COMPLETED',
          title: status == 'STARTED' ? 'Your trip has started' : 'Trip completed',
          body: status == 'STARTED'
              ? '${trip.driverName} is on the way ($route). Open the trip to follow the car.'
              : 'You arrived ($route). Tap to rate ${trip.driverName}.',
          senderId: trip.driverId,
          tripId: trip.id,
          requestId: doc.id,
        ),
      );
    }
    await batch.commit();
  }

  /// The driver's position while the trip is STARTED (live tracking).
  Future<void> updateLive(String tripId, double lat, double lng) => _trips.doc(tripId).update({
        'live': {'lat': lat, 'lng': lng, 'at': FieldValue.serverTimestamp()},
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
