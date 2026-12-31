import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/models/ride_request.dart';
import '../../core/models/trip.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';

enum TripSort { time, seats, price }

/// One line of the trips table, built from a trip or from a ride request.
class TripRow {
  const TripRow({
    required this.tripId,
    required this.time,
    required this.from,
    required this.to,
    required this.driver,
    required this.car,
    required this.available,
    required this.total,
    required this.price,
    required this.status,
  });

  final String tripId;
  final DateTime time;
  final String from;
  final String to;
  final String driver;
  final String car;
  final int available;
  final int total;
  final double price;
  final String status;

  /// In the "all trips" view a full trip says so; own trips keep their status.
  factory TripRow.fromTrip(Trip t, {bool mine = false}) => TripRow(
        tripId: t.id,
        time: t.departureTime,
        from: t.originName,
        to: t.destName,
        driver: t.driverName,
        car: t.driver['carModel'] as String? ?? '',
        available: t.availableSeats,
        total: t.totalSeats,
        price: t.pricePerSeat,
        status: mine ? t.shownStatus : '',
      );

  factory TripRow.fromRequest(RideRequest r) => TripRow(
        tripId: r.tripId,
        time: r.departureTime,
        from: r.originName,
        to: r.destName,
        driver: r.driverName,
        car: '',
        available: r.seats,
        total: 0,
        price: (r.trip['pricePerSeat'] as num?)?.toDouble() ?? 0,
        status: r.shownStatus,
      );
}

/// A real table: Time, From / To, Seats and Price on a phone; driver, car and
/// separate From and To columns are added when the screen is wide enough.
class TripsTable extends StatelessWidget {
  const TripsTable({
    super.key,
    required this.rows,
    required this.mine,
    required this.sort,
    required this.ascending,
    required this.onSort,
    required this.onOpen,
  });

  final List<TripRow> rows;
  final bool mine;
  final TripSort sort;
  final bool ascending;
  final ValueChanged<TripSort> onSort;
  final ValueChanged<TripRow> onOpen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 720;
      final widths = wide
          ? const <TableColumnWidth>[
              FixedColumnWidth(116),
              FlexColumnWidth(1.6),
              FlexColumnWidth(1.6),
              FlexColumnWidth(1.2),
              FlexColumnWidth(1.1),
              FixedColumnWidth(120),
              FixedColumnWidth(84),
            ]
          : <TableColumnWidth>[
              const FixedColumnWidth(82),
              const FlexColumnWidth(),
              FixedColumnWidth(mine ? 112 : 62),
              if (!mine) const FixedColumnWidth(62),
            ];
      final head = <Widget>[
        _head('Time', TripSort.time),
        if (wide) ...[_head('From'), _head('To'), _head('Driver'), _head('Car')] else _head('From / To'),
        mine ? _head('Status') : _head('Seats', TripSort.seats),
        if (wide || !mine) _head(wide ? 'Price' : 'JD', TripSort.price),
      ];

      final body = <TableRow>[];
      DateTime? day;
      for (final (i, r) in rows.indexed) {
        // A day line each time the date changes, when sorted by time.
        final newDay = sort == TripSort.time && !DateUtils.isSameDay(day, r.time);
        day = r.time;
        body.add(TableRow(
          decoration: BoxDecoration(
            color: i.isOdd ? const Color(0xFFF7FAF8) : Colors.white,
            border: Border(top: BorderSide(color: newDay && i > 0 ? AppColors.primary : AppColors.line)),
          ),
          children: [
            for (final c in _cells(r, wide, showDay: newDay || sort != TripSort.time))
              TableRowInkWell(
                onTap: () => onOpen(r),
                child: Padding(padding: const EdgeInsets.fromLTRB(12, 12, 4, 12), child: c),
              ),
          ],
        ));
      }

      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        foregroundDecoration:
            BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
        child: Material(
          type: MaterialType.transparency,
          child: Table(
            columnWidths: widths.asMap(),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(decoration: const BoxDecoration(color: AppColors.primaryDeep), children: head),
              ...body,
            ],
          ),
        ),
      );
    });
  }

  Widget _head(String label, [TripSort? by]) {
    final on = by != null && by == sort;
    final text = Padding(
      padding: const EdgeInsets.fromLTRB(12, 13, 2, 13),
      child: Row(
        children: [
          Flexible(
            child: Text(label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600, color: on ? AppColors.accent : Colors.white)),
          ),
          if (on)
            Icon(ascending ? Icons.arrow_drop_up : Icons.arrow_drop_down, size: 18, color: AppColors.accent),
        ],
      ),
    );
    if (by == null) return text;
    return Semantics(
      button: true,
      label: 'Sort by $label',
      child: InkWell(onTap: () => onSort(by), child: text),
    );
  }

  List<Widget> _cells(TripRow r, bool wide, {required bool showDay}) {
    const small = TextStyle(fontSize: 12, color: AppColors.muted);
    const strong = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, height: 1.35);
    final full = r.available < 1;
    Widget one(String s, [TextStyle style = strong]) =>
        Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);

    final time = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showDay)
          one(wide ? fmtDay(r.time) : _shortDay(r.time),
              const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.primary)),
        Text(fmtTime(r.time),
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
      ],
    );
    final seats = Text(full ? 'Full' : '${r.available} of ${r.total}',
        style: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w500, color: full ? AppColors.danger : AppColors.ink));
    final price = Text(NumberFormat('0.##').format(r.price),
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary));
    final status = Align(alignment: Alignment.centerLeft, child: StatusChip(r.status));

    if (wide) {
      return [
        time,
        one(r.from),
        one(r.to),
        one(r.driver),
        one(r.car.isEmpty ? '—' : r.car, small),
        mine ? status : seats,
        Text(fmtPrice(r.price),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary)),
      ];
    }
    return [
      time,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.from, maxLines: 2, overflow: TextOverflow.ellipsis, style: strong),
          Text('→ ${r.to}', maxLines: 2, overflow: TextOverflow.ellipsis, style: strong),
          const SizedBox(height: 2), one(r.driver, small)],
      ),
      mine ? status : seats,
      if (!mine) price,
    ];
  }

  static String _shortDay(DateTime d) {
    final s = fmtDay(d);
    return s.contains(',') ? DateFormat('EEE d').format(d) : s;
  }
}
