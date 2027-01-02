import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/card_scanner.dart';
import '../utils/format.dart';
import 'auth_repository.dart';

final licenseRepositoryProvider =
    Provider<LicenseRepository>((ref) => LicenseRepository(ref.watch(firestoreProvider)));

/// The signed-in driver's own license scan, or null.
final myLicenseProvider = FutureProvider.autoDispose<Uint8List?>((ref) async {
  final uid = ref.watch(authStateProvider).value?.uid;
  return uid == null ? null : ref.watch(licenseRepositoryProvider).latest(uid);
});

/// Keeps the license scan in `users/{uid}/notifications`, the one place that the
/// security rules let nobody but its owner read. The user's own document is
/// open to every signed-in user, so the scan must never go there. It has no
/// `createdAt`, so it does not show up in the Alerts list, which sorts by it.
class LicenseRepository {
  LicenseRepository(this._db);
  final FirebaseFirestore _db;

  static const type = 'LICENSE_SCAN';

  CollectionReference<Map<String, dynamic>> _private(String uid) =>
      _db.collection('users').doc(uid).collection('notifications');

  Future<void> save(String uid, Uint8List jpeg) async {
    if (jpeg.length > CardScanner.maxBytes) throw AppException('This photo is too large. Scan it again.');
    await _private(uid).add({
      'type': type,
      'senderId': uid,
      'isRead': false,
      'image': Blob(jpeg),
      'savedAt': Timestamp.now(),
    });
  }

  Future<Uint8List?> latest(String uid) async {
    // senderId too: others may write to this collection, but only as themselves.
    final snap = await _private(uid).where('type', isEqualTo: type).where('senderId', isEqualTo: uid).get();
    if (snap.docs.isEmpty) return null;
    final docs = snap.docs.map((d) => d.data()).toList()
      ..sort((a, b) => (b['savedAt'] as Timestamp).compareTo(a['savedAt'] as Timestamp));
    return (docs.first['image'] as Blob).bytes;
  }
}
