import '../models/vitals.dart';

/// Where alerts go so FAMILY phones can be notified (docs/DECISIONS.md D5).
/// Planned implementation: Firebase (Firestore + Cloud Messaging).
/// Until then this is a no-op so the rest of the app works.
abstract class CloudSink {
  Future<void> sendAlert(WatchAlert alert, {Vitals? lastVitals});
  Future<void> sendVitals(Vitals vitals);
}

class NoopCloudSink implements CloudSink {
  @override
  Future<void> sendAlert(WatchAlert alert, {Vitals? lastVitals}) async {}
  @override
  Future<void> sendVitals(Vitals vitals) async {}
}
