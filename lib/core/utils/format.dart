import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';

String fmtTime(DateTime d) => DateFormat('h:mm a').format(d);

String fmtDay(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff == -1) return 'Yesterday';
  return DateFormat('EEE, MMM d').format(d);
}

String fmtDayTime(DateTime d) => '${fmtDay(d)}, ${fmtTime(d)}';

String fmtPrice(num p) => '${NumberFormat('0.##').format(p)} JD';

String seatsLeft(int n) => switch (n) {
      <= 0 => 'Full',
      1 => '1 seat left',
      _ => '$n seats left',
    };

String fmtKm(double km) => km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';

/// How long until [d]: "in 25 min", "in 3 h", or "now" once it has passed.
String fmtIn(DateTime d) {
  final left = d.difference(DateTime.now());
  if (left.inMinutes < 1) return 'now';
  if (left.inMinutes < 60) return 'in ${left.inMinutes} min';
  if (left.inHours < 24) return 'in ${left.inHours} h';
  return 'in ${left.inDays} day${left.inDays == 1 ? '' : 's'}';
}

String fmtAgo(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  return fmtDay(d);
}

String genderLabel(String g) => switch (g) {
      'male' => 'Male only',
      'female' => 'Female only',
      _ => 'Any',
    };

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

/// An error with a message that is safe to show to the user.
class AppException implements Exception {
  AppException(this.message);
  final String message;

  @override
  String toString() => message;
}

String friendlyError(Object e) {
  if (e is AppException) return e.message;
  if (e is FirebaseException) {
    switch (e.code) {
      case 'permission-denied':
        return 'That action is not allowed.';
      case 'unavailable':
        return 'No internet connection. Try again.';
      case 'not-found':
        return 'This item no longer exists.';
    }
    return e.message ?? 'Something went wrong.';
  }
  return 'Something went wrong. Try again.';
}

void showError(BuildContext context, Object e) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.danger));
}

void showInfo(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
