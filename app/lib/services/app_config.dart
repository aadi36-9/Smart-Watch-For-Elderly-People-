/// Build-time secrets and runtime flags.
///   flutter run --dart-define=ONESIGNAL_APP_ID=... --dart-define=ONESIGNAL_REST_KEY=...
class AppConfig {
  static const osAppId = String.fromEnvironment('ONESIGNAL_APP_ID');
  static const osRestKey = String.fromEnvironment('ONESIGNAL_REST_KEY');

  /// Demo (fake watch) switch. Default ON while hardware is not ready (D29).
  /// For real-hardware builds: --dart-define=DEMO_ENABLED=false
  /// The demo code stays in the app; this only hides and blocks it.
  static const demoEnabled =
      bool.fromEnvironment('DEMO_ENABLED', defaultValue: true);

  static bool get pushConfigured => osAppId.isNotEmpty && osRestKey.isNotEmpty;

  /// Set in main() after Firebase.initializeApp() succeeds.
  static bool firebaseReady = false;
}
