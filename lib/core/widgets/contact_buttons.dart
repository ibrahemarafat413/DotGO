import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../services/location_service.dart';
import '../utils/links.dart';

/// Call, WhatsApp and directions for the other person on a confirmed ride.
class ContactButtons extends StatelessWidget {
  const ContactButtons({super.key, required this.phone, required this.text, this.goTo});

  final String phone;

  /// The first WhatsApp message, ready to edit.
  final String text;
  final GeoPos? goTo;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String label, Uri uri) => TextButton.icon(
          onPressed: () => openLink(context, uri),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            side: const BorderSide(color: AppColors.line),
          ),
          icon: Icon(icon, size: 18),
          label: Text(label),
        );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (phone.trim().isNotEmpty) ...[
          button(Icons.call_outlined, 'Call', callUri(phone)),
          button(Icons.chat_outlined, 'WhatsApp', whatsAppUri(phone, text)),
        ],
        if (goTo != null) button(Icons.navigation_outlined, 'Directions', directionsUri(goTo!)),
      ],
    );
  }
}
