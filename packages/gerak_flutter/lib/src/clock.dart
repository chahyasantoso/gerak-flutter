import 'dart:async' show Completer, scheduleMicrotask;
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderObject;
import 'package:flutter/scheduler.dart';
import 'package:gerak/gerak.dart';

/// The Flutter clock: `now` is a monotonic ms count and a scheduled tick runs at the next frame.
///
/// Within a frame, `now` holds still: every read from the frame's start to its end gives the same
/// time, so engines that draw in one frame agree. While a frame is drawn ([midFrame]), a run
/// started then (in `initState`, `didUpdateWidget`, a build, a route's ticker after the engine's
/// tick, or a watcher the tick calls) is drawn at once, so that frame shows it instead of the old
/// pose for a frame. Changes made while the frame's tickers run are drawn together once the tickers
/// are done, before the frame builds, so a route's ticker that sets several values costs one draw,
/// not one each. Between the frames of a motion, `now` stays at the last frame's time: a touch
/// handled between two frames changes what is on screen, and does not push the next frame past its
/// vsync time, so a motion under a finger steps as evenly as one alone. Start runs in a build on
/// nodes the building widget shows (its own or its children's): a write marks their [Moved] to
/// build, and Flutter only allows that below the widget being built. A run started while a frame
/// paints waits for the next tick, as between frames.
final class FrameClock implements HoldingFrameClock {
  final double Function()? _customNow;
  final Stopwatch? _watch;
  final Set<void Function()> _waiting = {};

  /// The binding that runs frames; the app's own when null.
  final SchedulerBinding? binding;

  /// With [now], time comes from it instead of the frame's vsync timestamp and stopwatch, as in a
  /// test that moves its own time.
  FrameClock({double Function()? now, this.binding})
    : _customNow = now,
      _watch = now == null ? (Stopwatch()..start()) : null,
      _lastDilation = timeDilation;

  /// When set, every [FrameClock] reads its time from it instead, as the scene check and reel
  /// render do so an app that makes its own clock runs on the test's fake time. Tests only.
  static double Function()? debugNowOverride;

  @override
  double now() {
    final override = debugNowOverride;
    if (override != null) return override();
    final scheduler = _scheduler;
    if (scheduler == null || !_inFrame(scheduler.schedulerPhase)) {
      return _readIdle();
    }
    if (!_latched) {
      _latched = true;
      _frameNow = _readFrame(scheduler);
      // Post-frame callbacks run at this frame's end, so the next frame reads afresh.
      scheduler.addPostFrameCallback((_) => _latched = false);
    }
    return _frameNow;
  }

  void _advanceIdleWatch() {
    final watch = _watch;
    if (watch == null) return;
    final us = watch.elapsedMicroseconds;
    final deltaUs = math.max(0, us - _lastWatchUs);
    _lastWatchUs = us;
    final dilation = _lastDilation > 0 ? _lastDilation : 1.0;
    _lastNow += (deltaUs / 1000) / dilation;
  }

  double _readIdle() {
    final custom = _customNow;
    if (custom != null) return custom();
    final dilation = timeDilation;
    if (dilation == _lastDilation && _betweenFrames) return _lastNow;
    _advanceIdleWatch();
    if (dilation != _lastDilation) {
      _lastDilation = dilation;
      _vsyncToClock = null;
    }
    return _lastNow;
  }

  // How long after a frame's read the next frame, already asked for, is still taken to follow it.
  // Past this (a stall, or an app out of sight that draws no frames) time goes on by itself.
  static const _followsWithinUs = 100000;

  /// Whether a frame was just read and the next is on its way.
  bool get _betweenFrames {
    final watch = _watch;
    final read = _frameReadUs;
    if (watch == null || read == null) return false;
    return watch.elapsedMicroseconds - read < _followsWithinUs &&
        (_scheduler?.hasScheduledFrame ?? false);
  }

  double _readFrame(SchedulerBinding scheduler) {
    final custom = _customNow;
    if (custom != null) return custom();
    final vsyncMs = scheduler.currentFrameTimeStamp.inMicroseconds / 1000;
    final dilation = timeDilation;
    // Anchor (or re-anchor when timeDilation changes) the binding's already-dilated monotonic
    // vsync timeline onto this clock's stopwatch timeline, so animated frames advance in exact
    // vsync steps (matching AnimationController / Ticker) rather than jittering with UI thread
    // wakeup latency.
    if (dilation != _lastDilation || _vsyncToClock == null) {
      _advanceIdleWatch();
      _lastDilation = dilation;
      _vsyncToClock = _lastNow - vsyncMs;
    } else {
      _lastWatchUs = _watch?.elapsedMicroseconds ?? 0;
    }
    _frameReadUs = _lastWatchUs;
    final t = math.max(_lastNow, vsyncMs + _vsyncToClock!);
    _lastNow = t;
    return t;
  }

  static bool _inFrame(SchedulerPhase? phase) => switch (phase) {
    SchedulerPhase.transientCallbacks ||
    SchedulerPhase.midFrameMicrotasks ||
    SchedulerPhase.persistentCallbacks => true,
    _ => false,
  };

  // Whether `now` is holding still for the frame being drawn, and the time it holds.
  bool _latched = false;
  double _frameNow = 0;
  double? _vsyncToClock;
  double _lastNow = 0;
  double _lastDilation;
  int _lastWatchUs = 0;
  int? _frameReadUs;

  SchedulerBinding? get _scheduler {
    if (binding case final binding?) return binding;
    try {
      return SchedulerBinding.instance;
    } on Object {
      return null;
    }
  }

  @override
  bool get midFrame {
    if (_stopped || _held > 0 || RenderObject.debugActivePaint != null) {
      return false;
    }
    return _inFrame(_scheduler?.schedulerPhase);
  }

  /// While the frame's tickers run, or the microtasks Flutter runs after them, [draw] waits for a
  /// microtask: those run before the frame builds, so the frame still shows the change.
  @override
  bool holdDraw(void Function() draw) {
    if (!midFrame) return false;
    switch (_scheduler?.schedulerPhase) {
      case SchedulerPhase.transientCallbacks:
      case SchedulerPhase.midFrameMicrotasks:
        scheduleMicrotask(draw);
        return true;
      case _:
        return false;
    }
  }

  // While above zero, no clock draws mid-frame: see [holdMidFrameDraws].
  static int _held = 0;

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
  /// never woken again. An engine's `dispose()` does not stop its clock, since one clock can serve
  /// several engines; stop it here in `dispose` when nothing else uses it. Either order with
  /// `engine.dispose()` is safe: a disposed engine writes nothing, whatever its clock still runs.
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

/// Runs [fn] with every [FrameClock]'s [FrameClock.midFrame] off, so runs it starts wait for the
/// next tick. For runs started while a frame paints, as a relayout's glide is.
T holdMidFrameDraws<T>(T Function() fn) {
  FrameClock._held += 1;
  try {
    return fn();
  } finally {
    FrameClock._held -= 1;
  }
}

/// A Flutter clock that stands still until [forward] moves it on.
///
/// For a running app that an outside program steps through its motion, with a picture after each
/// step. A frame Flutter draws for another reason doesn't move its time.
final class HeldClock implements HoldingFrameClock {
  double _now;
  late final FrameClock _inner;
  final Set<Completer<void>> _undrawn = {};

  /// Creates a held clock starting at [start] ms (default 0), using [binding] or the app's own.
  HeldClock({double start = 0, SchedulerBinding? binding}) : _now = start {
    _inner = FrameClock(now: () => _now, binding: binding);
  }

  /// The binding that runs frames; the app's own when null.
  SchedulerBinding? get binding => _inner.binding;

  @override
  double now() => _inner.now();

  @override
  bool get midFrame => _inner.midFrame;

  @override
  bool holdDraw(void Function() draw) => _inner.holdDraw(draw);

  @override
  void schedule(void Function() tick) => _inner.schedule(tick);

  /// Whether [stop] was called.
  bool get stopped => _inner.stopped;

  /// Moves the time on by [ms], and asks Flutter for a frame. The future completes once that frame,
  /// the first to show the new time, is drawn. After [stop] it does nothing.
  Future<void> forward(double ms) {
    if (!(ms >= 0 && ms.isFinite)) {
      throw ArgumentError.value(ms, 'ms', 'is not a time to go forward by');
    }
    if (stopped) return Future<void>.value();
    _now += ms;
    final drawn = Completer<void>();
    _undrawn.add(drawn);
    _inner.schedule(() {
      (binding ?? SchedulerBinding.instance).addPostFrameCallback((_) {
        if (_undrawn.remove(drawn)) drawn.complete();
      });
    });
    return drawn.future;
  }

  /// Cancels the frames this clock asked for, as [FrameClock.stop] does. Whoever waits for a
  /// [forward] waits no longer.
  void stop() {
    _inner.stop();
    for (final drawn in _undrawn) {
      drawn.complete();
    }
    _undrawn.clear();
  }
}
