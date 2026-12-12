/// Build-time secrets and runtime flags.
///   flutter run --dart-define=ONESIGNAL_APP_ID=... --dart-define=ONESIGNAL_REST_KEY=...
class AppConfig {
  static const osAppId = String.fromEnvironment('ONESIGNAL_APP_ID');
  static const osRestKey = String.fromEnvironment('ONESIGNAL_REST_KEY');

  static bool get pushConfigured => osAppId.isNotEmpty && osRestKey.isNotEmpty;

  /// Set in main() after Firebase.initializeApp() succeeds.
  static bool firebaseReady = false;
}
