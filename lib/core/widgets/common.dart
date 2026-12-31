import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../models/trip.dart';
import '../utils/format.dart';
import 'dot_go_logo.dart';
import 'initials_avatar.dart';

/// True when there is room for the side rail and the full trips table.
bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 860;

/// List padding that keeps the content in a readable column on wide screens.
EdgeInsets pagePadding(BuildContext context, {double max = 640, double top = 20, double bottom = 24}) {
  final side = (MediaQuery.sizeOf(context).width - max) / 2;
  final h = side > 20 ? side : 20.0;
  return EdgeInsets.fromLTRB(h, top, h, bottom);
}

/// White card with a hairline border.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Section title with an optional action on the right.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

/// Accepted / Pending / Rejected / Cancelled pill (mockup p.30).
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (Color color, String label) = switch (status) {
      'ACCEPTED' => (AppColors.accepted, 'Accepted'),
      'PENDING' => (AppColors.pending, 'Pending'),
      'REJECTED' => (AppColors.rejected, 'Rejected'),
      'CANCELLED' => (AppColors.muted, 'Cancelled'),
      'ACTIVE' => (AppColors.accepted, 'Active'),
      'STARTED' => (AppColors.pending, 'On the way'),
      'COMPLETED' => (AppColors.muted, 'Completed'),
      'EXPIRED' => (AppColors.muted, 'Expired'),
      _ => (AppColors.muted, status),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.11), borderRadius: BorderRadius.circular(8)),
      child: Text(label, maxLines: 1, softWrap: false, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

/// From and to, stacked and joined by the lane line.
class RouteLine extends StatelessWidget {
  const RouteLine({super.key, required this.from, required this.to, this.onDark = false});

  final String from;
  final String to;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
        fontSize: 14, height: 1.3, fontWeight: FontWeight.w500, color: onDark ? Colors.white : AppColors.ink);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: SizedBox(
              width: 11,
              child: CustomPaint(
                painter: LanePainter(
                  vertical: true,
                  start: onDark ? Colors.white : AppColors.primary,
                  dash: onDark ? Colors.white54 : const Color(0xFFB4C2BB),
                  end: AppColors.accent,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(from, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
                const SizedBox(height: 10),
                Text(to, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Trip summary used in search results and My Trips.
class TripCard extends StatelessWidget {
  const TripCard({super.key, required this.trip, this.onTap, this.showStatus = false});

  final Trip trip;
  final VoidCallback? onTap;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 12.5, color: AppColors.muted);
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(fmtDayTime(trip.departureTime),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              ),
              if (showStatus)
                StatusChip(trip.shownStatus)
              else
                Text(fmtPrice(trip.pricePerSeat),
                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          RouteLine(from: trip.originName, to: trip.destName),
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1)),
          Row(
            children: [
              InitialsAvatar(initials: initialsOf(trip.driverName), size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(trip.driverName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                    Text(
                      showStatus ? '${trip.takenSeats}/${trip.totalSeats} seats taken' : seatsLeft(trip.availableSeats),
                      style: small,
                    ),
                  ],
                ),
              ),
              if (!trip.smokingAllowed) const _Tag(Icons.smoke_free, 'No smoking'),
              if (trip.passengerGender != 'any') ...[
                const SizedBox(width: 10),
                _Tag(Icons.wc, genderLabel(trip.passengerGender)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.muted),
        const SizedBox(width: 3),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      ],
    );
  }
}

/// Centered grey message for empty lists.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: const Color(0xFFB4C2BB)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

/// Selectable option tile with a radio dot (Ride Preferences mockup p.32).
class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? AppColors.primarySoft : Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? AppColors.primary : AppColors.line, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ),
                Icon(
                  selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: selected ? AppColors.primary : const Color(0xFFB4C2BB),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
