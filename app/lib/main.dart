import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'ble/watch_service.dart';
import 'screens/home_screen.dart';
import 'services/cloud_sink.dart';
import 'services/notification_service.dart';
import 'services/telegram_cloud_sink.dart';

const _tgToken = String.fromEnvironment('TG_BOT_TOKEN');
const _tgChat = String.fromEnvironment('TG_CHAT_ID');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final notifier = NotificationService();
  await notifier.init();
  // No Telegram credentials given -> alerts stay on this phone only.
  final CloudSink sink = (_tgToken.isEmpty || _tgChat.isEmpty)
      ? NoopCloudSink()
      : TelegramCloudSink(botToken: _tgToken, chatId: _tgChat);
  runApp(
    ChangeNotifierProvider(
      create: (_) => WatchService(notifier, sink)..start(),
      child: const ElderWatchApp(),
    ),
  );
}

class ElderWatchApp extends StatelessWidget {
  const ElderWatchApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ElderWatch',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}
