import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../models/app_notification.dart';
import '../repositories/auth_repository.dart';
import '../repositories/notification_repository.dart';

/// Shows a phone notification for each new alert while the app is open or in
/// the background. (Alerts sent while the app is fully closed appear the next
/// time it opens; true push needs a server, which the free plan doesn't have.)
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Called with the trip id when the user taps a notification.
  void Function(String tripId)? onOpenTrip;

  Future<void> init() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (r) {
          final tripId = r.payload;
          if (tripId != null && tripId.isNotEmpty) onOpenTrip?.call(tripId);
        },
      );
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _ready = true;
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
  }

  Future<void> show(AppNotification n) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: n.id.hashCode & 0x7fffffff,
        title: n.title,
        body: n.body,
        payload: n.tripId,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'dotgo_alerts',
            'Ride alerts',
            channelDescription: 'Requests, acceptances and trip updates',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (e) {
      debugPrint('Could not show notification: $e');
    }
  }
}

/// Watches the alerts list and raises a phone notification for each new unread
/// one. The first load is skipped so old alerts don't fire again on launch.
final notificationWatcherProvider = Provider<void>((ref) {
  NotificationService.instance.onOpenTrip = (tripId) => ref.read(routerProvider).push(Routes.trip(tripId));
  String? primedFor;
  final seen = <String>{};
  ref.listen(notificationsProvider, (prev, next) {
    if (next.isLoading || !next.hasValue) return;
    final uid = ref.read(authStateProvider).value?.uid ?? '';
    final now = next.value!;
    if (primedFor != uid) {
      // First list for this account: remember it, don't replay it.
      primedFor = uid;
      seen
        ..clear()
        ..addAll(now.map((n) => n.id));
      return;
    }
    for (final n in now) {
      if (seen.add(n.id) && !n.isRead) NotificationService.instance.show(n);
    }
  });
});
