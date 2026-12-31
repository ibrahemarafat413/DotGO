import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/ride_request.dart';
import '../models/trip.dart';
import '../services/clock.dart';
import '../services/location_service.dart';
import '../utils/format.dart';
import 'auth_repository.dart';
import 'trip_repository.dart';

final requestRepositoryProvider = Provider<RequestRepository>(
  (ref) => RequestRepository(ref.watch(firestoreProvider)),
);

/// Every request the signed-in passenger has sent, newest first.
final myRequestsProvider = StreamProvider<List<RideRequest>>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(firestoreProvider)
      .collection('rideRequests')
      .where('passengerId', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(RideRequest.fromDoc).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
});

/// Pending requests on the signed-in driver's trips, newest first.
final incomingRequestsProvider = StreamProvider<List<RideRequest>>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(firestoreProvider)
      .collection('rideRequests')
      .where('driverId', isEqualTo: uid)
      .where('status', isEqualTo: 'PENDING')
      .snapshots()
      .map((s) => s.docs.map(RideRequest.fromDoc).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
});

/// The pending requests a driver can still answer: the trip has not left yet.
final openRequestsProvider = Provider.autoDispose<AsyncValue<List<RideRequest>>>((ref) {
  ref.watch(clockProvider);
  return ref.watch(incomingRequestsProvider).whenData((l) => l.where((r) => !r.isExpired).toList());
});

/// Accepted passengers on one of the signed-in driver's trips.
final tripPassengersProvider = StreamProvider.autoDispose.family<List<RideRequest>, String>((ref, tripId) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(firestoreProvider)
      .collection('rideRequests')
      .where('driverId', isEqualTo: uid)
      .where('tripId', isEqualTo: tripId)
      .where('status', isEqualTo: 'ACCEPTED')
      .snapshots()
      .map((s) => s.docs.map(RideRequest.fromDoc).toList());
});

class RequestRepository {
  RequestRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _requests => _db.collection('rideRequests');
  DocumentReference<Map<String, dynamic>> _trip(String id) => _db.collection('trips').doc(id);
  DocumentReference<Map<String, dynamic>> _newNotification(String uid) =>
      _db.collection('users').doc(uid).collection('notifications').doc();

  /// Use Case 5. The request id is `tripId_passengerId`, so a second request
  /// for the same trip is rejected by the rules.
  Future<void> sendRequest({required AppUser me, required String tripId, String message = '', GeoPos? pickup}) async {
    final reqRef = _requests.doc('${tripId}_${me.uid}');
    final accepted = await _requests.where('passengerId', isEqualTo: me.uid).get();
    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(_trip(tripId));
        if (!snap.exists) throw AppException('This trip no longer exists.');
        final trip = Trip.fromDoc(snap);
        if (trip.driverId == me.uid) throw AppException('You cannot request your own trip.');
        if (!trip.isActive || trip.hasDeparted) throw AppException('This trip is no longer available.');
        if (trip.availableSeats < 1) throw AppException('No seats left on this trip.');
        if (trip.passengerGender != 'any' && trip.passengerGender != me.gender) {
          throw AppException('This driver accepts ${trip.passengerGender} passengers only.');
        }
        for (final r in accepted.docs.map(RideRequest.fromDoc)) {
          if (r.status != 'ACCEPTED' || r.departureTime.isBefore(DateTime.now())) continue;
          if (r.departureTime.difference(trip.departureTime).abs() < TripRepository.minGap) {
            throw AppException('You already have a ride at ${fmtDayTime(r.departureTime)}.');
          }
        }
        tx.set(reqRef, {
          'tripId': trip.id,
          'driverId': trip.driverId,
          'passengerId': me.uid,
          'passenger': {'name': me.fullName, 'gender': me.gender, 'phone': me.phone},
          'trip': {
            'originName': trip.originName,
            'destName': trip.destName,
            'departureTime': Timestamp.fromDate(trip.departureTime),
            'pricePerSeat': trip.pricePerSeat,
            'driverName': trip.driverName,
          },
          'seats': 1,
          'message': message.trim(),
          if (pickup != null) 'pickup': GeoPoint(pickup.lat, pickup.lng),
          'status': 'PENDING',
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.set(
          _newNotification(trip.driverId),
          AppNotification.build(
            type: 'NEW_REQUEST',
            title: 'New ride request',
            body: '${me.fullName} wants 1 seat: ${trip.originName} → ${trip.destName}.',
            senderId: me.uid,
            tripId: trip.id,
            requestId: reqRef.id,
          ),
        );
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw AppException('You already sent a request for this trip.');
      }
      rethrow;
    }
  }

  /// Use Case 6 (driver) + System Use Case 5. One transaction takes the seat and
  /// accepts the request. If two accepts race for the last seat, Firestore
  /// retries the slower one, which then sees 0 seats and fails.
  Future<void> accept(RideRequest request) {
    return _db.runTransaction((tx) async {
      final tripSnap = await tx.get(_trip(request.tripId));
      final reqSnap = await tx.get(_requests.doc(request.id));
      if (!tripSnap.exists || !reqSnap.exists) throw AppException('This request no longer exists.');
      final trip = Trip.fromDoc(tripSnap);
      if (reqSnap.data()?['status'] != 'PENDING') throw AppException('This request is no longer pending.');
      if (!trip.isActive || trip.hasDeparted) throw AppException('This trip is no longer active.');
      if (trip.availableSeats < 1) throw AppException('No seats remaining on this trip.');

      tx.update(tripSnap.reference, {
        'availableSeats': trip.availableSeats - 1,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(reqSnap.reference, {'status': 'ACCEPTED', 'respondedAt': FieldValue.serverTimestamp()});
      tx.set(
        _newNotification(request.passengerId),
        AppNotification.build(
          type: 'REQUEST_ACCEPTED',
          title: 'Request accepted',
          body: '${trip.driverName} accepted your ride: ${trip.originName} → ${trip.destName}, '
              '${fmtDayTime(trip.departureTime)}.',
          senderId: request.driverId,
          tripId: trip.id,
          requestId: request.id,
        ),
      );
    });
  }

  /// Use Case 7 (driver).
  Future<void> reject(RideRequest request, {String reason = ''}) {
    final batch = _db.batch();
    batch.update(_requests.doc(request.id), {
      'status': 'REJECTED',
      'rejectReason': reason.trim(),
      'respondedAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _newNotification(request.passengerId),
      AppNotification.build(
        type: 'REQUEST_REJECTED',
        title: 'Request declined',
        body: '${request.driverName} declined your request for ${request.originName} → ${request.destName}.',
        senderId: request.driverId,
        tripId: request.tripId,
        requestId: request.id,
      ),
    );
    return batch.commit();
  }

  /// Use Case 6 (passenger). Only while the request is still pending.
  Future<void> cancel(RideRequest request) {
    if (!request.isPending) throw AppException('Only pending requests can be cancelled.');
    final batch = _db.batch();
    batch.update(_requests.doc(request.id), {'status': 'CANCELLED', 'respondedAt': FieldValue.serverTimestamp()});
    batch.set(
      _newNotification(request.driverId),
      AppNotification.build(
        type: 'REQUEST_CANCELLED',
        title: 'Request cancelled',
        body: '${request.passengerName} cancelled their request for ${request.originName} → ${request.destName}.',
        senderId: request.passengerId,
        tripId: request.tripId,
        requestId: request.id,
      ),
    );
    return batch.commit();
  }
}
