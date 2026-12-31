import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/repositories/notification_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';

/// Use Case 8: Receive Notifications. Updates in real time.
class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alerts'),
        actions: [
          if (ref.watch(unreadCountProvider) > 0)
            TextButton(
              onPressed: () => ref.read(notificationActionsProvider).markAllRead(),
              child: const Text('Mark all read'),
            ),
          const SizedBox(width: 12),
        ],
      ),
      body: alerts.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(icon: Icons.error_outline, message: friendlyError(e)),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(icon: Icons.notifications_none, message: 'No notifications yet.');
          }
          return ListView.separated(
            padding: pagePadding(context),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final n = list[i];
              final (IconData icon, Color color) = switch (n.type) {
                'REQUEST_ACCEPTED' => (Icons.check_circle, AppColors.accepted),
                'REQUEST_REJECTED' => (Icons.cancel, AppColors.rejected),
                'TRIP_CANCELLED' || 'REQUEST_CANCELLED' => (Icons.event_busy, AppColors.muted),
                'TRIP_STARTED' => (Icons.directions_car, AppColors.accepted),
                'TRIP_CHANGED' => (Icons.schedule, AppColors.pending),
                'TRIP_COMPLETED' => (Icons.flag, AppColors.accepted),
                _ => (Icons.person_add_alt_1, AppColors.pending),
              };
              return AppCard(
                onTap: () {
                  if (!n.isRead) ref.read(notificationActionsProvider).markRead(n.id);
                  if (n.tripId != null) context.push(Routes.trip(n.tripId!));
                },
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: color),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(n.body, style: const TextStyle(fontSize: 13)),
                          const SizedBox(height: 4),
                          Text(fmtAgo(n.createdAt), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                        ],
                      ),
                    ),
                    if (!n.isRead)
                      const Padding(
                        padding: EdgeInsets.only(left: 8, top: 4),
                        child: Icon(Icons.circle, size: 10, color: AppColors.primary),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
