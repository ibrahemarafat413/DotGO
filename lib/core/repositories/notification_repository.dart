import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_notification.dart';
import 'auth_repository.dart';

/// The signed-in user's latest notifications, newest first.
final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(firestoreProvider)
      .collection('users')
      .doc(uid)
      .collection('notifications')
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(AppNotification.fromDoc).toList());
});

final unreadCountProvider = Provider<int>((ref) {
  final list = ref.watch(notificationsProvider).value ?? const [];
  return list.where((n) => !n.isRead).length;
});

final notificationActionsProvider = Provider<NotificationActions>((ref) => NotificationActions(ref));

class NotificationActions {
  NotificationActions(this._ref);
  final Ref _ref;

  Future<void> markRead(String id) async {
    final uid = _ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    await _ref
        .read(firestoreProvider)
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .doc(id)
        .update({'isRead': true});
  }

  Future<void> markAllRead() async {
    final uid = _ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    final db = _ref.read(firestoreProvider);
    final batch = db.batch();
    for (final n in _ref.read(notificationsProvider).value ?? const []) {
      if (n.isRead) continue;
      batch.update(db.collection('users').doc(uid).collection('notifications').doc(n.id), {'isRead': true});
    }
    await batch.commit();
  }
}
