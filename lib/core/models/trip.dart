import 'package:cloud_firestore/cloud_firestore.dart';

/// Mirrors `trips/{tripId}`.
class Trip {
  const Trip({
    required this.id,
    required this.driverId,
    required this.driver,
    required this.originAreaId,
    required this.originName,
    required this.destAreaId,
    required this.destName,
    required this.departureTime,
    required this.totalSeats,
    required this.availableSeats,
    required this.pricePerSeat,
    required this.smokingAllowed,
    required this.passengerGender,
    required this.note,
    required this.status,
    this.liveLat,
    this.liveLng,
    this.liveAt,
  });

  final String id;
  final String driverId;

  /// Snapshot of the driver at posting time: name, gender, ratingAvg,
  /// ratingCount, carModel, carColor, plateNumber, hasAC.
  final Map<String, dynamic> driver;
  final String originAreaId;
  final String originName;
  final String destAreaId;
  final String destName;
  final DateTime departureTime;
  final int totalSeats;
  final int availableSeats;
  final double pricePerSeat;
  final bool smokingAllowed;
  final String passengerGender; // 'any' | 'male' | 'female'
  final String note;
  final String status; // ACTIVE | STARTED | COMPLETED | CANCELLED

  /// The driver's last shared position while the trip is STARTED.
  final double? liveLat;
  final double? liveLng;
  final DateTime? liveAt;
  bool get hasLive => liveLat != null && liveLng != null;

  String get driverName => driver['name'] as String? ?? 'Driver';
  String get carLine => [driver['carModel'], driver['carColor'], driver['plateNumber']]
      .where((e) => e != null && '$e'.isNotEmpty)
      .join(' · ');
  int get takenSeats => totalSeats - availableSeats;
  bool get isActive => status == 'ACTIVE';
  bool get isUpcoming => (status == 'ACTIVE' || status == 'STARTED');
  bool get hasDeparted => departureTime.isBefore(DateTime.now());

  factory Trip.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final live = d['live'] as Map<String, dynamic>?;
    return Trip(
      id: doc.id,
      driverId: d['driverId'] as String? ?? '',
      driver: (d['driver'] as Map<String, dynamic>?) ?? const {},
      originAreaId: d['originAreaId'] as String? ?? '',
      originName: d['originName'] as String? ?? '',
      destAreaId: d['destAreaId'] as String? ?? '',
      destName: d['destName'] as String? ?? '',
      departureTime: (d['departureTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      totalSeats: (d['totalSeats'] as num?)?.toInt() ?? 0,
      availableSeats: (d['availableSeats'] as num?)?.toInt() ?? 0,
      pricePerSeat: (d['pricePerSeat'] as num?)?.toDouble() ?? 0,
      smokingAllowed: d['smokingAllowed'] as bool? ?? false,
      passengerGender: d['passengerGender'] as String? ?? 'any',
      note: d['note'] as String? ?? '',
      status: d['status'] as String? ?? 'ACTIVE',
      liveLat: (live?['lat'] as num?)?.toDouble(),
      liveLng: (live?['lng'] as num?)?.toDouble(),
      liveAt: (live?['at'] as Timestamp?)?.toDate(),
    );
  }
}
