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

  /// When set, every [FrameClock] reads its time from it instead, as the scene check and reel
  /// render do so an app that makes its own clock runs on the test's fake time. Tests only.
  static double Function()? debugNowOverride;

  @override
  double now() => (debugNowOverride ?? _now)();

  @override
  void schedule(void Function() tick) {
    if (!_waiting.add(tick)) return;
    final scheduler = binding ?? SchedulerBinding.instance;
    late final int id;
    id = scheduler.scheduleFrameCallback((_) {
      _debugPending.remove(id);
      _waiting.remove(tick);
      tick();
    });
    if (debugNowOverride != null) _debugPending[id] = scheduler;
  }

  static final Map<int, SchedulerBinding> _debugPending = {};

  /// Cancels every frame a [FrameClock] asked for while [debugNowOverride] was set, so a scene
  /// whose engines outlive its widgets leaves no frame behind when a test ends. Tests only.
  static void debugCancelPending() {
    for (final MapEntry(key: id, value: scheduler) in _debugPending.entries) {
      scheduler.cancelFrameCallbackWithId(id);
    }
    _debugPending.clear();
  }
}
