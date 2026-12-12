import 'package:flutter/material.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:provider/provider.dart';

import 'ble/watch_service.dart';
import 'screens/family_screen.dart';
import 'screens/home_screen.dart';
import 'screens/role_screen.dart';
import 'services/app_settings.dart';
import 'services/cloud_sink.dart';
import 'services/family_service.dart';
import 'services/notification_service.dart';
import 'services/onesignal_cloud_sink.dart';

// Passed at build time, never committed:
//   flutter run --dart-define=ONESIGNAL_APP_ID=... --dart-define=ONESIGNAL_REST_KEY=...
const _osAppId = String.fromEnvironment('ONESIGNAL_APP_ID');
const _osRestKey = String.fromEnvironment('ONESIGNAL_REST_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  final notifier = NotificationService();
  await notifier.init();
  if (_osAppId.isNotEmpty) {
    OneSignal.initialize(_osAppId);
    await OneSignal.Notifications.requestPermission(true);
  }
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        Provider.value(value: notifier),
      ],
      child: const ElderWatchApp(),
    ),
  );
}

class ElderWatchApp extends StatelessWidget {
  const ElderWatchApp({super.key});

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AppSettings>().role;
    return MaterialApp(
      title: 'ElderWatch',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: switch (role) {
        AppRole.none => const RoleScreen(),
        AppRole.elder => const _ElderRoot(),
        AppRole.family => const _FamilyRoot(),
      },
    );
  }
}

class _ElderRoot extends StatelessWidget {
  const _ElderRoot();

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) {
        final code = ctx.read<AppSettings>().familyCode;
        // Without OneSignal credentials, alerts stay on this phone only.
        final CloudSink sink = (_osAppId.isEmpty || _osRestKey.isEmpty)
            ? NoopCloudSink()
            : OneSignalCloudSink(
                appId: _osAppId, restKey: _osRestKey, familyCode: code);
        return WatchService(ctx.read<NotificationService>(), sink)..start();
      },
      child: const HomeScreen(),
    );
  }
}

class _FamilyRoot extends StatelessWidget {
  const _FamilyRoot();

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) =>
          FamilyService()..start(ctx.read<AppSettings>().familyCode),
      child: const FamilyScreen(),
    );
  }
}
