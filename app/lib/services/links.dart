import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens Google Maps (or the browser) at a coordinate. No API key, no cost.
Future<void> openInMaps(double lat, double lon) async {
  final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lon');
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (e) {
    debugPrint('Could not open maps: $e');
  }
}

/// Opens the dialer with the number filled in. The user still presses call.
Future<void> dialNumber(String phone) async {
  final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (cleaned.isEmpty) return;
  try {
    await launchUrl(Uri(scheme: 'tel', path: cleaned));
  } catch (e) {
    debugPrint('Could not open dialer: $e');
  }
}
