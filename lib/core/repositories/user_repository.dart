import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';
import 'auth_repository.dart';

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepository(ref.watch(firestoreProvider)),
);

/// Any user's public profile, live (used by Driver Profile).
final userByIdProvider = StreamProvider.autoDispose.family<AppUser?, String>((ref, uid) {
  return ref
      .watch(firestoreProvider)
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((doc) => doc.exists ? AppUser.fromDoc(doc) : null);
});

class UserRepository {
  UserRepository(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) => _db.collection('users').doc(uid);

  Future<void> updateProfile(String uid, {required String fullName, required String phone, required String gender}) {
    return _doc(uid).update({
      'fullName': fullName.trim(),
      'phone': phone.trim(),
      'gender': gender,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Saves vehicle details and turns driver mode on.
  Future<void> saveDriver(
    String uid, {
    required String licenseNumber,
    required String carModel,
    required String carColor,
    required String plateNumber,
    required int seatCapacity,
    required bool hasAC,
  }) {
    return _doc(uid).update({
      'isDriver': true,
      'activeMode': 'driver',
      'driver': {
        'licenseNumber': licenseNumber.trim(),
        'carModel': carModel.trim(),
        'carColor': carColor.trim(),
        'plateNumber': plateNumber.trim().toUpperCase(),
        'seatCapacity': seatCapacity,
        'hasAC': hasAC,
      },
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setMode(String uid, String mode) =>
      _doc(uid).update({'activeMode': mode, 'updatedAt': FieldValue.serverTimestamp()});

  Future<void> setPreferences(String uid, {required String rideWithGender, required String passengerGender}) {
    return _doc(uid).update({
      'preferences': {'rideWithGender': rideWithGender, 'passengerGender': passengerGender},
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
