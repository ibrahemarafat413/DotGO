import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/areas.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/request_repository.dart';
import '../../core/repositories/trip_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../search/choose_area_screen.dart';
import '../search/results_screen.dart';
import 'trips_table.dart';

/// The trips table: every trip of the coming week, or only the user's own.
class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  bool _mine = false;
  DateTime? _day; // null = the whole week
  Area? _from;
  TripSort _sort = TripSort.time;
  bool _ascending = true;

  void _sortBy(TripSort s) => setState(() {
        _ascending = _sort == s ? !_ascending : true;
        _sort = s;
      });

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider).value;
    final driving = me?.inDriverMode ?? false;
    final AsyncValue<List<TripRow>> rows;
    if (!_mine) {
      rows = ref.watch(upcomingTripsProvider).whenData((all) {
        final now = DateTime.now();
        final open = all.where((t) => t.departureTime.isAfter(now)).toList();
        return [for (final t in driving ? open : filterTripsFor(me, open, keepFull: true)) TripRow.fromTrip(t)];
      });
    } else if (driving) {
      rows = ref.watch(myTripsProvider).whenData((l) => [for (final t in l) TripRow.fromTrip(t, mine: true)]);
    } else {
      rows = ref.watch(myRequestsProvider).whenData((l) => [for (final r in l) TripRow.fromRequest(r)]);
    }

    return Scaffold(
      appBar: AppBar(titleSpacing: 20, title: const Text('Trips table')),
      floatingActionButton: driving
          ? FloatingActionButton.extended(
              onPressed: () => context.push(Routes.postTrip),
              icon: const Icon(Icons.add),
              label: const Text('Post a trip'),
            )
          : null,
      body: ListView(
        padding: pagePadding(context, max: 1080, top: 4, bottom: 96),
        children: [
          SegmentedButton<bool>(
            segments: [
              const ButtonSegment(value: false, label: Text('All trips')),
              ButtonSegment(value: true, label: Text(driving ? 'My trips' : 'My rides')),
            ],
            selected: {_mine},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _mine = s.first),
          ),
          const SizedBox(height: 14),
          if (!_mine) ...[
            DayStrip(selected: _day, onSelected: (d) => setState(() => _day = d)),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: const Icon(Icons.trip_origin, size: 16, color: AppColors.primary),
                label: Text(_from == null ? 'From any area' : 'From ${_from!.name}'),
                onPressed: () async {
                  final a = await pickSpot(context);
                  if (a != null && mounted) setState(() => _from = a.area);
                },
                deleteButtonTooltipMessage: 'Show all areas',
                onDeleted: _from == null ? null : () => setState(() => _from = null),
              ),
            ),
            const SizedBox(height: 14),
          ],
          rows.when(
            loading: () => const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => EmptyState(icon: Icons.wifi_off, message: friendlyError(e)),
            data: (all) => _table(all, driving),
          ),
        ],
      ),
    );
  }

  Widget _table(List<TripRow> all, bool driving) {
    final list = all.where((r) {
      if (_mine) return true;
      if (_day != null && !DateUtils.isSameDay(r.time, _day)) return false;
      return _from == null || r.from == _from!.name;
    }).toList();
    if (list.isEmpty) {
      return AppCard(
        child: EmptyState(
          icon: Icons.table_rows_outlined,
          message: _mine
              ? (driving ? 'You have not posted any trips yet.' : 'You have not requested any rides yet.')
              : 'No trips match.\nTry another day or area.',
        ),
      );
    }
    list.sort((a, b) {
      final c = switch (_sort) {
        TripSort.time => 0,
        TripSort.seats => a.available.compareTo(b.available),
        TripSort.price => a.price.compareTo(b.price),
      };
      final r = c != 0 ? c : a.time.compareTo(b.time);
      return _ascending ? r : -r;
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TripsTable(
          rows: list,
          mine: _mine,
          sort: _sort,
          ascending: _ascending,
          onSort: _sortBy,
          onOpen: (r) => context.push(Routes.trip(r.tripId)),
        ),
        const SizedBox(height: 10),
        Text('${list.length} ${list.length == 1 ? 'trip' : 'trips'}. Tap a row for details, a heading to sort.',
            style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
      ],
    );
  }
}

/// "All" plus the next seven days.
class DayStrip extends StatelessWidget {
  const DayStrip({super.key, required this.selected, required this.onSelected});

  final DateTime? selected;
  final ValueChanged<DateTime?> onSelected;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = [for (var i = 0; i < 7; i++) DateTime(now.year, now.month, now.day + i)];
    Widget cell(String top, String bottom, bool on, VoidCallback tap) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Material(
            color: on ? AppColors.primary : Colors.white,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: on ? AppColors.primary : AppColors.line),
            ),
            child: InkWell(
              onTap: tap,
              child: Container(
                constraints: const BoxConstraints(minWidth: 54),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(top, style: TextStyle(fontSize: 11.5, color: on ? Colors.white : AppColors.muted)),
                    const SizedBox(height: 2),
                    Text(bottom,
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600, color: on ? Colors.white : AppColors.ink)),
                  ],
                ),
              ),
            ),
          ),
        );
    return SizedBox(
      height: 60,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          cell('All', 'Week', selected == null, () => onSelected(null)),
          for (final (i, d) in days.indexed)
            cell(i == 0 ? 'Today' : DateFormat('EEE').format(d), '${d.day}', DateUtils.isSameDay(d, selected),
                () => onSelected(d)),
        ],
      ),
    );
  }
}
