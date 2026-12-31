import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/models/ride_request.dart';
import '../../core/models/trip.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/rating_repository.dart';
import '../../core/repositories/request_repository.dart';
import '../../core/data/spot.dart';
import '../../core/repositories/trip_repository.dart';
import '../../core/repositories/user_repository.dart';
import '../../core/services/clock.dart';
import '../../core/services/live_tracker.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/links.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/contact_buttons.dart';
import '../../core/widgets/initials_avatar.dart';
import '../../core/widgets/trip_map.dart';
import '../search/choose_area_screen.dart';

/// Mockup p.29. Passengers request a seat here (Use Cases 4 and 5);
/// the trip's driver manages it here (Driver Use Case 4).
class TripDetailsScreen extends ConsumerStatefulWidget {
  const TripDetailsScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends ConsumerState<TripDetailsScreen> {
  bool _busy = false;
  int _stars = 0;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && done != null) showInfo(context, done);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(clockProvider);
    final tripAsync = ref.watch(tripProvider(widget.tripId));
    final me = ref.watch(currentUserProvider).value;
    final myRequests = ref.watch(myRequestsProvider).value ?? const <RideRequest>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Trip details')),
      body: tripAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(icon: Icons.error_outline, message: friendlyError(e)),
        data: (trip) {
          if (trip == null) {
            return const EmptyState(icon: Icons.search_off, message: 'This trip is no longer available.');
          }
          final isOwner = me?.uid == trip.driverId;
          RideRequest? mine;
          for (final r in myRequests) {
            if (r.tripId == trip.id) mine = r;
          }
          final passengers =
              isOwner ? ref.watch(tripPassengersProvider(trip.id)).value ?? const <RideRequest>[] : const <RideRequest>[];
          final problem = isOwner && trip.status == 'STARTED' ? ref.watch(liveSharingProvider) : null;
          return ListView(
            padding: pagePadding(context),
            children: [
              Row(
                children: [
                  Expanded(child: RouteLine(from: trip.originName, to: trip.destName)),
                  if (trip.shownStatus != 'ACTIVE') StatusChip(trip.shownStatus),
                ],
              ),
              const SizedBox(height: 14),
              TripMap(trip: trip, pickups: isOwner ? passengers : [?mine]),
              if (trip.status == 'STARTED')
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          isOwner
                              ? (problem ?? 'Passengers see your car on the map while Dot Go is open.')
                              : (trip.hasLive
                                  ? _carNews(trip, mine)
                                  : 'Waiting for the driver\'s position…'),
                          style: TextStyle(
                              fontSize: 13, color: problem == null ? AppColors.muted : AppColors.danger),
                        ),
                      ),
                      if (problem != null)
                        TextButton(
                          onPressed: () => ref.invalidate(liveSharingProvider),
                          child: const Text('Try again'),
                        ),
                    ],
                  ),
                )
              else if (trip.isCurrent)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text(
                    trip.hasDeparted ? 'Running late. Not started yet.' : 'Leaves ${fmtIn(trip.departureTime)}.',
                    style: const TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ),
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  children: [
                    InkWell(
                      onTap: isOwner ? null : () => context.push(Routes.driver(trip.driverId)),
                      child: Row(
                        children: [
                          InitialsAvatar(initials: initialsOf(trip.driverName), size: 48),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(trip.driverName,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                Text(trip.carLine, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                                Text(
                                  ratingLabel(ref.watch(driverRatingProvider(trip.driverId)).value),
                                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                          if (!isOwner) const Icon(Icons.chevron_right, color: AppColors.muted),
                        ],
                      ),
                    ),
                    const Divider(height: 28),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Fact('Departure', fmtTime(trip.departureTime), sub: fmtDay(trip.departureTime)),
                        _Fact(
                          'Seats left',
                          '${trip.availableSeats} ${trip.availableSeats == 1 ? 'seat' : 'seats'}',
                          red: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Fact('Price', fmtPrice(trip.pricePerSeat), red: true, sub: 'cash, per seat'),
                        _Fact('Passengers', genderLabel(trip.passengerGender),
                            sub: trip.smokingAllowed ? 'Smoking allowed' : 'No smoking'),
                      ],
                    ),
                    if (trip.note.isNotEmpty) ...[
                      const Divider(height: 28),
                      Align(alignment: Alignment.centerLeft, child: Text(trip.note)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (isOwner) ..._ownerActions(trip) else ..._passengerActions(trip, mine),
            ],
          );
        },
      ),
    );
  }

  /// How far the car is from where this passenger waits.
  String _carNews(Trip trip, RideRequest? mine) {
    final wait = mine?.pickup ?? startOf(trip);
    final ago = 'Updated ${fmtAgo(trip.liveAt ?? DateTime.now())}.';
    if (wait == null || mine?.status != 'ACCEPTED') return 'Car position on the map. $ago';
    final km = kmBetween((lat: trip.liveLat!, lng: trip.liveLng!), wait);
    if (km < 0.15) return '${trip.driverName} is at your pickup point. $ago';
    return '${trip.driverName} is ${fmtKm(km)} from your pickup point, about ${roughMinutes(km)} min. $ago';
  }

  /// Pickup point and message, then the request.
  Future<void> _request(Trip trip) async {
    final me = ref.read(currentUserProvider).value;
    if (me == null) return;
    final message = TextEditingController();
    Spot? pickup;
    final send = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Request a seat', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.location_on_outlined, color: AppColors.primary),
                title: Text(pickup?.label ?? 'At the trip\'s starting point'),
                subtitle: Text(pickup == null
                    ? 'Tap to send your own location instead'
                    : '${fmtKm(kmBetween(pickup!.pos, startOf(trip) ?? pickup!.pos))} from the starting point. '
                        'Only this driver sees it.'),
                trailing: pickup == null
                    ? const Icon(Icons.chevron_right)
                    : IconButton(
                        tooltip: 'Use the starting point',
                        icon: const Icon(Icons.close),
                        onPressed: () => setSheet(() => pickup = null),
                      ),
                onTap: () async {
                  final s = await pickSpot(ctx);
                  if (s != null) setSheet(() => pickup = s);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: message,
                maxLength: 140,
                decoration: const InputDecoration(labelText: 'Message to the driver (optional)'),
              ),
              const SizedBox(height: 8),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send request')),
            ],
          ),
        ),
      ),
    );
    if (send != true) return;
    await _run(
      () => ref.read(requestRepositoryProvider).sendRequest(
            me: me,
            tripId: trip.id,
            message: message.text,
            pickup: pickup?.pos,
          ),
      done: 'Request sent. The driver will respond soon.',
    );
  }

  List<Widget> _passengerActions(Trip trip, RideRequest? mine) {
    final me = ref.read(currentUserProvider).value;
    if (mine != null) {
      return [
        AppCard(
          child: Row(
            children: [
              const Expanded(child: Text('Your request', style: TextStyle(fontWeight: FontWeight.w700))),
              StatusChip(mine.shownStatus),
            ],
          ),
        ),
        if (mine.status == 'REJECTED' && mine.rejectReason.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text('Driver\'s note: ${mine.rejectReason}', style: const TextStyle(color: AppColors.muted)),
          ),
        if (mine.status == 'ACCEPTED' && trip.isCurrent) ...[
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Contact ${trip.driverName}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                ContactButtons(
                  phone: ref.watch(userByIdProvider(trip.driverId)).value?.phone ?? '',
                  text: 'Hi ${trip.driverName}, I\'m ${mine.passengerName}, your Dot Go passenger '
                      '(${trip.originName} to ${trip.destName}, ${fmtTime(trip.departureTime)}).',
                  goTo: mine.pickup == null ? startOf(trip) : null,
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () => openLink(context, shareUri(trip)),
                  icon: const Icon(Icons.shield_outlined, size: 18),
                  label: const Text('Send trip details to family or a friend'),
                ),
              ],
            ),
          ),
        ],
        if (mine.status == 'ACCEPTED' && trip.status == 'COMPLETED') ...[
          const SizedBox(height: 12),
          _ratingCard(trip, mine.passengerId),
        ],
        if (mine.isPending) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () async {
                    if (!await _confirm('Cancel request?', 'The driver will be told you cancelled.', 'Cancel request')) {
                      return;
                    }
                    await _run(() => ref.read(requestRepositoryProvider).cancel(mine), done: 'Request cancelled.');
                  },
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Cancel request'),
          ),
        ],
      ];
    }
    final unavailable = !trip.isActive || trip.hasDeparted || trip.availableSeats < 1;
    return [
      FilledButton(
        onPressed: (_busy || unavailable || me == null)
            ? null
            : () => _request(trip),
        child: Text(unavailable
            ? (trip.availableSeats < 1 && trip.isActive ? 'No seats left' : 'Trip unavailable')
            : 'Request ride'),
      ),
    ];
  }

  /// Shown to an accepted passenger once the trip is completed.
  Widget _ratingCard(Trip trip, String passengerId) {
    final given = ref.watch(myRatingProvider(trip.id));
    if (given.isLoading) return const SizedBox.shrink();
    final stars = given.value;
    if (stars != null) {
      return AppCard(
        child: Row(
          children: [
            const Expanded(child: Text('Your rating', style: TextStyle(fontWeight: FontWeight.w700))),
            for (var i = 1; i <= 5; i++)
              Icon(i <= stars ? Icons.star : Icons.star_border, color: const Color(0xFFE5A800), size: 22),
          ],
        ),
      );
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Rate ${trip.driverName}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: () => setState(() => _stars = i),
                  icon: Icon(i <= _stars ? Icons.star : Icons.star_border, color: const Color(0xFFE5A800), size: 34),
                ),
            ],
          ),
          TextField(
            controller: _comment,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Comment (optional)'),
          ),
          FilledButton(
            onPressed: (_busy || _stars == 0)
                ? null
                : () => _run(
                      () => ref.read(ratingRepositoryProvider).rate(
                            trip: trip,
                            passengerId: passengerId,
                            stars: _stars,
                            comment: _comment.text,
                          ),
                      done: 'Thanks for rating.',
                    ),
            child: const Text('Submit rating'),
          ),
        ],
      ),
    );
  }

  List<Widget> _ownerActions(Trip trip) {
    final repo = ref.read(tripRepositoryProvider);
    return [
      FilledButton.icon(
        onPressed: () => context.push(Routes.tripPassengers(trip.id)),
        icon: const Icon(Icons.group_outlined),
        label: Text('Passengers (${trip.takenSeats}/${trip.totalSeats})'),
      ),
      if (trip.isCurrent && trip.isActive) ...[
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _edit(trip),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy || !trip.canStart
                    ? null
                    : () => _run(() => repo.setStatus(trip, 'STARTED'), done: 'Trip started. Drive safe.'),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start trip'),
              ),
            ),
          ],
        ),
        if (!trip.canStart)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('You can start the trip from one hour before it leaves.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: _busy
              ? null
              : () async {
                  final warn = trip.takenSeats > 0
                      ? '${trip.takenSeats} accepted passenger(s) will be notified that the trip is cancelled.'
                      : 'Passengers will no longer see this trip.';
                  if (!await _confirm('Cancel this trip?', warn, 'Cancel trip')) return;
                  await _run(() => repo.cancelTrip(trip), done: 'Trip cancelled.');
                },
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('Cancel trip'),
        ),
      ],
      if (trip.status == 'STARTED') ...[
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _run(() => repo.setStatus(trip, 'COMPLETED'), done: 'Trip completed.'),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('End trip'),
        ),
      ],
      if (!trip.isCurrent) ...[
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => context.push(Routes.postTrip, extra: trip),
          icon: const Icon(Icons.replay),
          label: const Text('Post this trip again'),
        ),
      ],
    ];
  }

  Future<void> _edit(Trip trip) async {
    final locked = trip.takenSeats > 0;
    final price = TextEditingController(text: '${trip.pricePerSeat}');
    final note = TextEditingController(text: trip.note);
    var when = trip.departureTime;
    final save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Edit trip', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              if (locked)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Passengers are already accepted, so you can only move the time by up to 30 minutes and change the note.',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule, color: AppColors.primary),
                title: Text(fmtDayTime(when)),
                subtitle: const Text('Departure time'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(when));
                  if (t != null) setSheet(() => when = DateTime(when.year, when.month, when.day, t.hour, t.minute));
                },
              ),
              if (!locked) ...[
                TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Cost share per seat', suffixText: 'JD'),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: note,
                maxLength: 140,
                decoration: const InputDecoration(labelText: 'Note for passengers'),
              ),
              const SizedBox(height: 8),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save changes')),
            ],
          ),
        ),
      ),
    );
    if (save != true) return;
    final newPrice = double.tryParse(price.text.trim());
    await _run(
      () => ref.read(tripRepositoryProvider).updateTrip(
            trip,
            departureTime: when == trip.departureTime ? null : when,
            pricePerSeat: locked ? null : newPrice,
            note: note.text,
          ),
      done: 'Trip updated.',
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value, {this.sub, this.red = false});

  final String label;
  final String value;
  final String? sub;
  final bool red;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: red ? AppColors.primary : AppColors.ink)),
          if (sub != null) Text(sub!, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ],
      ),
    );
  }
}
