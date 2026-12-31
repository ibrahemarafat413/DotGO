import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/location_service.dart';

/// Mirrors `rideRequests/{tripId_passengerId}`.
class RideRequest {
  const RideRequest({
    required this.id,
    required this.tripId,
    required this.driverId,
    required this.passengerId,
    required this.passenger,
    required this.trip,
    required this.seats,
    required this.message,
    required this.status,
    required this.rejectReason,
    required this.createdAt,
    this.pickup,
  });

  final String id;
  final String tripId;
  final String driverId;
  final String passengerId;

  /// Snapshot: name, gender, phone.
  final Map<String, dynamic> passenger;

  /// Snapshot: originName, destName, departureTime, pricePerSeat, driverName.
  final Map<String, dynamic> trip;
  final int seats;
  final String message;
  final String status; // PENDING | ACCEPTED | REJECTED | CANCELLED
  final String rejectReason;
  final DateTime createdAt;

  /// Where the passenger wants to be picked up, if not at the trip's start.
  final GeoPos? pickup;

  String get passengerName => passenger['name'] as String? ?? 'Passenger';
  String get driverName => trip['driverName'] as String? ?? 'Driver';
  String get originName => trip['originName'] as String? ?? '';
  String get destName => trip['destName'] as String? ?? '';
  DateTime get departureTime => (trip['departureTime'] as Timestamp?)?.toDate() ?? DateTime.now();
  bool get isPending => status == 'PENDING';

  /// Nobody answered before the trip left.
  bool get isExpired => isPending && departureTime.isBefore(DateTime.now());
  String get shownStatus => isExpired ? 'EXPIRED' : status;

  factory RideRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final p = d['pickup'];
    return RideRequest(
      id: doc.id,
      tripId: d['tripId'] as String? ?? '',
      driverId: d['driverId'] as String? ?? '',
      passengerId: d['passengerId'] as String? ?? '',
      passenger: (d['passenger'] as Map<String, dynamic>?) ?? const {},
      trip: (d['trip'] as Map<String, dynamic>?) ?? const {},
      seats: (d['seats'] as num?)?.toInt() ?? 1,
      message: d['message'] as String? ?? '',
      status: d['status'] as String? ?? 'PENDING',
      rejectReason: d['rejectReason'] as String? ?? '',
      // Null for a moment while the server timestamp is still pending.
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      pickup: p is GeoPoint ? (lat: p.latitude, lng: p.longitude) : null,
    );
  }
}
