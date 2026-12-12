import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'ble/watch_service.dart';
import 'screens/home_screen.dart';
import 'services/cloud_sink.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final notifier = NotificationService();
  await notifier.init();
  runApp(
    ChangeNotifierProvider(
      create: (_) => WatchService(notifier, NoopCloudSink())..start(),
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
