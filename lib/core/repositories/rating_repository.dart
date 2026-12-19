import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/trip.dart';
import '../utils/format.dart';
import 'auth_repository.dart';

/// A driver's rating, worked out from the `ratings` collection.
/// (No server code on the free plan, so nothing is stored on the user document.)
typedef RatingSummary = ({double avg, int count});

String ratingLabel(RatingSummary? r) =>
    (r == null || r.count == 0) ? 'No ratings yet' : '★ ${r.avg.toStringAsFixed(1)} (${r.count} ${r.count == 1 ? 'rating' : 'ratings'})';

final ratingRepositoryProvider = Provider<RatingRepository>(
  (ref) => RatingRepository(ref.watch(firestoreProvider)),
);

final driverRatingProvider = StreamProvider.autoDispose.family<RatingSummary, String>((ref, driverId) {
  return ref
      .watch(firestoreProvider)
      .collection('ratings')
      .where('driverId', isEqualTo: driverId)
      .snapshots()
      .map((s) {
    if (s.docs.isEmpty) return (avg: 0.0, count: 0);
    final total = s.docs.fold<int>(0, (acc, d) => acc + ((d.data()['stars'] as num?)?.toInt() ?? 0));
    return (avg: total / s.docs.length, count: s.docs.length);
  });
});

/// The stars the signed-in passenger gave this trip, or null if not rated yet.
final myRatingProvider = StreamProvider.autoDispose.family<int?, String>((ref, tripId) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(null);
  return ref
      .watch(firestoreProvider)
      .collection('ratings')
      .doc('${tripId}_$uid')
      .snapshots()
      .map((d) => d.exists ? (d.data()?['stars'] as num?)?.toInt() : null);
});

class RatingRepository {
  RatingRepository(this._db);
  final FirebaseFirestore _db;

  /// One rating per passenger per completed trip.
  Future<void> rate({required Trip trip, required String passengerId, required int stars, String comment = ''}) async {
    if (stars < 1 || stars > 5) throw AppException('Choose 1 to 5 stars.');
    if (trip.status != 'COMPLETED') throw AppException('You can rate the driver once the trip is completed.');
    final ref = _db.collection('ratings').doc('${trip.id}_$passengerId');
    if ((await ref.get()).exists) throw AppException('You already rated this trip.');
    await ref.set({
      'tripId': trip.id,
      'driverId': trip.driverId,
      'passengerId': passengerId,
      'stars': stars,
      'comment': comment.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
