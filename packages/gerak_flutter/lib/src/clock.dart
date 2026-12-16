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
    if (_stopped || !_waiting.add(tick)) return;
    final scheduler = binding ?? SchedulerBinding.instance;
    late final int id;
    id = scheduler.scheduleFrameCallback((_) {
      _debugPending.remove(id);
      _frames.remove(id);
      _waiting.remove(tick);
      if (!_stopped) tick();
    });
    _frames[id] = scheduler;
    if (debugNowOverride != null) _debugPending[id] = scheduler;
  }

  final Map<int, SchedulerBinding> _frames = {};
  bool _stopped = false;

  /// Whether [stop] was called.
  bool get stopped => _stopped;

  /// Cancels the frames this clock asked for and never asks for another, so the engine on it is
  /// never woken again. Call it in `dispose`, before disposing the writer, so an engine stopped
  /// mid-motion writes nothing to a disposed writer.
  void stop() {
    _stopped = true;
    for (final MapEntry(key: id, value: scheduler) in _frames.entries) {
      scheduler.cancelFrameCallbackWithId(id);
      _debugPending.remove(id);
    }
    _frames.clear();
    _waiting.clear();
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
