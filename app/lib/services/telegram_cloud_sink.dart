import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/vitals.dart';
import 'cloud_sink.dart';

/// Sends alerts to a family Telegram chat via a bot. Free, no server, no card.
/// Credentials come from --dart-define so they are never committed:
///   flutter run --dart-define=TG_BOT_TOKEN=... --dart-define=TG_CHAT_ID=...
/// See docs/DECISIONS.md D5.
class TelegramCloudSink implements CloudSink {
  TelegramCloudSink({required this.botToken, required this.chatId});

  final String botToken;
  final String chatId;
  final List<String> _queue = []; // messages that failed (phone offline)

  @override
  Future<void> sendAlert(WatchAlert alert, {Vitals? lastVitals}) async {
    final b = StringBuffer('⚠️ ${alert.title}\n${alert.at.toLocal()}');
    if (lastVitals != null) {
      if (lastVitals.heartRate > 0) b.write('\nHeart rate: ${lastVitals.heartRate} bpm');
      if (lastVitals.tempC != null) {
        b.write('\nTemp: ${lastVitals.tempC!.toStringAsFixed(1)} °C');
      }
      if (lastVitals.gpsFix) {
        b.write('\nhttps://maps.google.com/?q=${lastVitals.lat},${lastVitals.lon}');
      } else {
        b.write('\nLocation unavailable (no GPS fix)');
      }
    }
    _queue.add(b.toString());
    await _flush();
  }

  /// Telegram is for alerts only. Streaming vitals here would spam the chat.
  @override
  Future<void> sendVitals(Vitals vitals) async {}

  Future<void> _flush() async {
    while (_queue.isNotEmpty) {
      if (!await _post(_queue.first)) return; // keep for next attempt
      _queue.removeAt(0);
    }
  }

  Future<bool> _post(String text) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client
          .postUrl(Uri.https('api.telegram.org', '/bot$botToken/sendMessage'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({'chat_id': chatId, 'text': text}));
      final res = await req.close();
      await res.drain<void>();
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('Telegram send failed: $e');
      return false;
    } finally {
      client.close();
    }
  }
}
