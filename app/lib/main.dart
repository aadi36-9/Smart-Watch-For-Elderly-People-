import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:provider/provider.dart';

import 'ble/watch_service.dart';
import 'screens/family_screen.dart';
import 'screens/home_screen.dart';
import 'screens/name_gate_screen.dart';
import 'screens/role_screen.dart';
import 'services/app_config.dart';
import 'theme/carewatch_theme.dart';
import 'services/app_settings.dart';
import 'services/cloud_sink.dart';
import 'services/composite_cloud_sink.dart';
import 'services/family_service.dart';
import 'services/medication_service.dart';
import 'services/firestore_cloud_sink.dart';
import 'services/notification_service.dart';
import 'services/onesignal_cloud_sink.dart';
import 'services/profile_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  final notifier = NotificationService();
  await notifier.init();

  if (AppConfig.osAppId.isNotEmpty) {
    OneSignal.initialize(AppConfig.osAppId);
    await OneSignal.Notifications.requestPermission(true);
  }
  try {
    await Firebase.initializeApp(); // needs google-services.json (see README)
    AppConfig.firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase not configured: $e');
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
      theme: careWatchTheme(Brightness.light),
      darkTheme: careWatchTheme(Brightness.dark),
      themeMode: context.watch<AppSettings>().themeMode,
      home: switch (role) {
        AppRole.none => const RoleScreen(),
        AppRole.elder => const _ElderRoot(),
        AppRole.family => const _FamilyRoot(),
      },
    );
  }
}

/// Push + database sink for one pairing token. Each caller gets its own copy.
CloudSink _buildSink(String token) {
  final sinks = <CloudSink>[
    if (AppConfig.pushConfigured)
      OneSignalCloudSink(
          appId: AppConfig.osAppId, restKey: AppConfig.osRestKey, familyCode: token),
    if (AppConfig.firebaseReady) FirestoreCloudSink(token),
  ];
  return sinks.isEmpty ? NoopCloudSink() : CompositeCloudSink(sinks);
}

class _ElderRoot extends StatelessWidget {
  const _ElderRoot();

  @override
  Widget build(BuildContext context) {
    final token = context.watch<AppSettings>().familyCode;
    return MultiProvider(
      key: ValueKey(token), // new token -> fresh service and sinks
      providers: [
        ChangeNotifierProvider<MedicationService>(
          create: (ctx) => MedicationService(token, ctx.read<NotificationService>(),
              ring: true, sink: _buildSink(token))
            ..start(),
        ),
        ChangeNotifierProvider<WatchService>(
      create: (ctx) {
        // Re-publish the profile whenever the token is new (first run, or after
        // "New code"), so family always sees it. Fire and forget.
        final profile = ctx.read<AppSettings>().profile;
        if (AppConfig.firebaseReady && !profile.isEmpty) {
          ProfileService(token).pushProfile(profile);
        }
        final med = ctx.read<AppSettings>().emergency;
        if (AppConfig.firebaseReady && !med.isEmpty) {
          ProfileService(token).pushMedical(med);
        }
        return WatchService(ctx.read<NotificationService>(), _buildSink(token))..start();
      },
        ),
      ],
      child: const HomeScreen(),
    );
  }
}

class _FamilyRoot extends StatelessWidget {
  const _FamilyRoot();

  @override
  Widget build(BuildContext context) {
    // No name, no connection (D31).
    if (context.watch<AppSettings>().familyName.trim().length < 2) {
      return const NameGateScreen();
    }
    final s0 = context.read<AppSettings>();
    return MultiProvider(
      key: ValueKey(s0.familyCode),
      providers: [
        ChangeNotifierProvider<MedicationService>(
          create: (ctx) => MedicationService(s0.familyCode, ctx.read<NotificationService>(), ring: false)..start(),
        ),
        ChangeNotifierProvider<FamilyService>(
      create: (ctx) {
        final s = ctx.read<AppSettings>();
        // Announce this phone to the elder (name may be empty until set).
        ProfileService(s.familyCode)
            .registerMember(s.memberId, s.familyName.trim());
        return FamilyService()..start(s.familyCode);
      },
        ),
      ],
      child: const FamilyScreen(),
    );
  }
}
