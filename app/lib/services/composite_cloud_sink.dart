import '../models/vitals.dart';
import 'cloud_sink.dart';

/// Sends to several sinks at once (push + database). One slow or offline sink
/// cannot block the others: each call gives up waiting after 15 s.
class CompositeCloudSink implements CloudSink {
  CompositeCloudSink(this.sinks);
  final List<CloudSink> sinks;

  Future<void> _all(Future<void> Function(CloudSink s) call) => Future.wait(
        sinks.map((s) => call(s)
            .timeout(const Duration(seconds: 15), onTimeout: () {})
            .catchError((_) {})),
      );

  @override
  Future<void> sendAlert(WatchAlert alert, {Vitals? lastVitals}) =>
      _all((s) => s.sendAlert(alert, lastVitals: lastVitals));

  @override
  Future<void> sendVitals(Vitals vitals) => _all((s) => s.sendVitals(vitals));
}
