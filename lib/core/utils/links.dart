import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/trip.dart';
import '../services/location_service.dart';
import 'format.dart';

/// 0790000001 -> 962790000001, the form WhatsApp needs.
String internationalPhone(String phone) {
  var p = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (p.startsWith('00')) p = p.substring(2);
  if (p.startsWith('0')) p = '962${p.substring(1)}';
  return p;
}

Uri callUri(String phone) => Uri(scheme: 'tel', path: '+${internationalPhone(phone)}');
Uri whatsAppUri(String phone, String text) =>
    Uri.https('wa.me', '/${internationalPhone(phone)}', {'text': text});

/// Opens turn-by-turn directions to a point in Google Maps.
Uri directionsUri(GeoPos to) => Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${to.lat},${to.lng}',
      'travelmode': 'driving',
    });

/// What a passenger sends to family or friends before a ride.
String shareText(Trip t) => 'I\'m riding with ${t.driverName} on Dot Go: ${t.originName} to ${t.destName}, '
    '${fmtDayTime(t.departureTime)}. Car: ${t.carLine}.';
Uri shareUri(Trip t) => Uri.https('wa.me', '/', {'text': shareText(t)});

Future<void> openLink(BuildContext context, Uri uri) async {
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) showInfo(context, 'No app on this device can open that.');
}
