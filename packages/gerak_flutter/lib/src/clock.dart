import 'package:flutter/scheduler.dart';
import 'package:gerak/gerak.dart';

/// The Flutter clock: `now` is a monotonic ms count and a scheduled tick runs at the next frame.
final class FrameClock implements Clock {
  final double Function() _now;
  final Set<void Function()> _waiting = {};

  /// The binding that runs frames; the app's own when null.
  final SchedulerBinding? binding;

  /// With [now], time comes from it instead of a stopwatch, as in a test that moves its own time.
  FrameClock({double Function()? now, this.binding})
    : _now = now ?? _stopwatch();

  static double Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsedMicroseconds / 1000;
  }

  @override
  double now() => _now();

  @override
  void schedule(void Function() tick) {
    if (!_waiting.add(tick)) return;
    (binding ?? SchedulerBinding.instance).scheduleFrameCallback((_) {
      _waiting.remove(tick);
      tick();
    });
  }
}
