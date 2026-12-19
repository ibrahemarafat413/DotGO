import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../models/trip.dart';
import '../utils/format.dart';
import 'initials_avatar.dart';

/// White rounded card used across the mockups.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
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
      _ => (AppColors.muted, status),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

/// "● University ─────── ● Downtown" strip.
class RouteLine extends StatelessWidget {
  const RouteLine({super.key, required this.from, required this.to});

  final String from;
  final String to;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 8, color: AppColors.red),
          const SizedBox(width: 6),
          Flexible(child: Text(from, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
          const Expanded(child: Divider(indent: 8, endIndent: 8, color: Color(0xFFD5D5D8))),
          const Icon(Icons.circle, size: 8, color: AppColors.ink),
          const SizedBox(width: 6),
          Flexible(child: Text(to, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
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
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(initials: initialsOf(trip.driverName), size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(trip.driverName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(fmtDayTime(trip.departureTime), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ],
                ),
              ),
              if (showStatus)
                StatusChip(trip.status)
              else
                Text(fmtPrice(trip.pricePerSeat),
                    style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w800, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          RouteLine(from: trip.originName, to: trip.destName),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.person_outline, size: 16, color: AppColors.muted),
              const SizedBox(width: 4),
              Text(
                showStatus
                    ? '${trip.takenSeats}/${trip.totalSeats} seats taken'
                    : '${trip.availableSeats} ${trip.availableSeats == 1 ? 'seat' : 'seats'} left',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const Spacer(),
              if (!trip.smokingAllowed) const _Tag(Icons.smoke_free, 'No smoking'),
              if (trip.passengerGender != 'any') ...[
                const SizedBox(width: 8),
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
            Icon(icon, size: 48, color: const Color(0xFFCFCFD3)),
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
        color: selected ? AppColors.redSoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? AppColors.red : Colors.transparent, width: 1.5),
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
                  color: selected ? AppColors.red : const Color(0xFFCFCFD3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
