import 'package:cloud_firestore/cloud_firestore.dart';

/// Mirrors `users/{uid}` from section 5 of the build plan.
class AppUser {
  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final String gender; // 'male' | 'female'
  final bool isDriver;
  final String activeMode; // 'passenger' | 'driver'
  final Map<String, dynamic>? driver;
  final bool driverVerified;
  final Map<String, dynamic> preferences;
  final double ratingAvg;
  final int ratingCount;

  const AppUser({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.gender,
    this.isDriver = false,
    this.activeMode = 'passenger',
    this.driver,
    this.driverVerified = false,
    this.preferences = const {'rideWithGender': 'any'},
    this.ratingAvg = 0,
    this.ratingCount = 0,
  });

  bool get inDriverMode => isDriver && activeMode == 'driver';
  String get rideWithGender => preferences['rideWithGender'] as String? ?? 'any';
  String get passengerGenderPref => preferences['passengerGender'] as String? ?? 'any';
  int get seatCapacity => (driver?['seatCapacity'] as num?)?.toInt() ?? 4;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return AppUser(
      uid: doc.id,
      fullName: d['fullName'] as String? ?? '',
      email: d['email'] as String? ?? '',
      phone: d['phone'] as String? ?? '',
      gender: d['gender'] as String? ?? 'male',
      isDriver: d['isDriver'] as bool? ?? false,
      activeMode: d['activeMode'] as String? ?? 'passenger',
      driver: d['driver'] as Map<String, dynamic>?,
      driverVerified: d['driverVerified'] as bool? ?? false,
      preferences: (d['preferences'] as Map<String, dynamic>?) ?? const {'rideWithGender': 'any'},
      ratingAvg: (d['ratingAvg'] as num?)?.toDouble() ?? 0,
      ratingCount: (d['ratingCount'] as num?)?.toInt() ?? 0,
    );
  }

  /// Fields for the first write on sign-up. Must satisfy the `users` create rule.
  Map<String, dynamic> toNewDoc() => {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'gender': gender,
        'isDriver': false,
        'activeMode': 'passenger',
        'driver': null,
        'driverVerified': false,
        'preferences': {'rideWithGender': 'any'},
        'ratingAvg': 0,
        'ratingCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
}
