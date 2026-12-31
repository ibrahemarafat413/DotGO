import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ticks twice a minute, so lists drop trips whose time has passed without
/// waiting for a change in the database.
final clockProvider = StreamProvider.autoDispose<DateTime>(
  (ref) => Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now()),
);
