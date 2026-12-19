import 'package:cloud_firestore/cloud_firestore.dart';

/// Mirrors `users/{uid}/notifications/{id}`.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.tripId,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String type; // NEW_REQUEST | REQUEST_ACCEPTED | REQUEST_REJECTED | REQUEST_CANCELLED | TRIP_CANCELLED
  final String title;
  final String body;
  final String? tripId;
  final bool isRead;
  final DateTime createdAt;

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return AppNotification(
      id: doc.id,
      type: d['type'] as String? ?? '',
      title: d['title'] as String? ?? '',
      body: d['body'] as String? ?? '',
      tripId: d['tripId'] as String?,
      isRead: d['isRead'] as bool? ?? false,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  /// The document written by the sender's app. Must satisfy the notifications create rule.
  static Map<String, dynamic> build({
    required String type,
    required String title,
    required String body,
    required String senderId,
    String? tripId,
    String? requestId,
  }) =>
      {
        'type': type,
        'title': title,
        'body': body,
        'senderId': senderId,
        'tripId': tripId,
        'requestId': requestId,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      };
}
