import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/trip_repository.dart';
import '../utils/format.dart';
import 'location_service.dart';

/// Sends the driver's position to the trip under way, from any screen, for as
/// long as the app is open. The state is null when all is well, or a message
/// that explains why passengers can't see the car.
final liveSharingProvider = NotifierProvider<LiveSharing, String?>(LiveSharing.new);

class LiveSharing extends Notifier<String?> {
  /// At most one write every 5 seconds, to stay well inside the free quota.
  static const every = Duration(seconds: 5);

  @override
  String? build() {
    final tripId = ref.watch(myTripsProvider.select((trips) {
      for (final t in trips.value ?? const []) {
        // A trip nobody ended stops sharing after 12 hours.
        if (t.status == 'STARTED' && DateTime.now().difference(t.departureTime).inHours < 12) return t.id as String;
      }
      return null;
    }));
    if (tripId == null) return null;

    final repo = ref.watch(tripRepositoryProvider);
    var last = DateTime.fromMillisecondsSinceEpoch(0);
    final sub = ref.watch(locationServiceProvider).watch().listen(
      (p) async {
        final now = DateTime.now();
        if (now.difference(last) < every) return;
        last = now;
        try {
          await repo.updateLive(tripId, p.lat, p.lng);
        } catch (e) {
          debugPrint('Live location not sent: $e');
        }
      },
      onError: (Object e) => state = 'Passengers can\'t see your car. ${friendlyError(e)}',
    );
    ref.onDispose(sub.cancel);
    return null;
  }
}
