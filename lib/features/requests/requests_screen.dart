import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/models/ride_request.dart';
import '../../core/repositories/request_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/initials_avatar.dart';

/// Mockup p.30: My Requests with All / Pending / Accepted / Rejected tabs (Use Case 7).
class RequestsScreen extends ConsumerWidget {
  const RequestsScreen({super.key});

  static const _tabs = [('All', null), ('Pending', 'PENDING'), ('Accepted', 'ACCEPTED'), ('Rejected', 'REJECTED')];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(myRequestsProvider);
    return DefaultTabController(
      length: _tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Requests'),
          bottom: TabBar(
            labelColor: AppColors.red,
            indicatorColor: AppColors.red,
            unselectedLabelColor: AppColors.muted,
            tabs: [for (final t in _tabs) Tab(text: t.$1)],
          ),
        ),
        body: requests.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => EmptyState(icon: Icons.error_outline, message: friendlyError(e)),
          data: (all) => TabBarView(
            children: [
              for (final t in _tabs)
                _RequestList(all.where((r) => t.$2 == null || r.status == t.$2).toList()),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList(this.items);

  final List<RideRequest> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const EmptyState(icon: Icons.receipt_long_outlined, message: 'No requests here yet.');
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final r = items[i];
        return AppCard(
          onTap: () => context.push(Routes.trip(r.tripId)),
          child: Column(
            children: [
              Row(
                children: [
                  InitialsAvatar(initials: initialsOf(r.driverName), size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.driverName, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(fmtDayTime(r.departureTime),
                            style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  StatusChip(r.status),
                ],
              ),
              const SizedBox(height: 12),
              RouteLine(from: r.originName, to: r.destName),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('Sent ${fmtAgo(r.createdAt)}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  const Spacer(),
                  const Icon(Icons.person_outline, size: 16, color: AppColors.muted),
                  Text(' ${r.seats} seat', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
