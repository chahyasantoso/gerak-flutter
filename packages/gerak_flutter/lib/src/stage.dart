import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;

import 'clock.dart';
import 'widget.dart';

/// Bundles a gerak [clock], [engine], named [GerakNode] cache, and named [PausableTime] cache
/// into a single lifecycle-managed stage for Flutter apps.
///
/// Use [GerakStage] for long-lived, stage-owned nodes and timelines shared across a screen or app.
/// Nodes returned by [node] are owned and disposed by [dispose]. For transient, widget-owned nodes
/// that should be removed when a single widget unmounts, use `GerakOwner` instead.
class GerakStage {
  /// The clock driving [engine].
  ///
  /// When created by this stage (no external clock supplied), [dispose] stops it if it is a
  /// [FrameClock]. An externally injected clock is never stopped by [dispose].
  final Clock clock;

  /// The gerak engine managed by this stage.
  final Engine<Object?> engine;

  final bool _ownsClock;
  final Map<String, GerakNode> _nodes = {};
  final Map<String, PausableTime> _pausables = {};
  bool _disposed = false;

  /// Creates a [GerakStage] with an optional [clock], [writer], initial [policy] and [history].
  ///
  /// When [clock] is omitted, an owned [FrameClock] is created and stopped on [dispose].
  /// When [writer] is omitted, a [WidgetWriter] is created; pass a custom writer (such as
  /// `routeWriters(WidgetWriter(), CanvasWriter(...))`) to drive additional render targets on the
  /// same engine.
  ///
  /// [history] is how many ms back [Engine.rewindTo] can go, 0 for not at all. A node taken out
  /// then hides at once, but its [GerakNode.onRemoved] waits until no rewind can bring it back. A
  /// widget that waits for that to close a gap, such as a `GerakPresence`, belongs on a stage
  /// without a history.
  GerakStage({
    Clock? clock,
    Writer<Object?>? writer,
    MotionPolicy policy = MotionPolicy.full,
    double history = 0,
  }) : this._(
         clock ?? FrameClock(),
         clock == null,
         writer ?? WidgetWriter(),
         policy,
         history,
       );

  GerakStage._(
    this.clock,
    this._ownsClock,
    Writer<Object?> writer,
    MotionPolicy policy,
    double history,
  ) : engine = createEngine<Object?>(
        clock: clock,
        writer: writer,
        policy: policy,
        history: history,
      );

  /// The active [MotionPolicy] on [engine].
  MotionPolicy get policy => engine.policy;

  /// Updates the active [MotionPolicy] on [engine].
  set policy(MotionPolicy value) => engine.policy = value;

  /// Whether [dispose] has been called on this stage.
  bool get disposed => _disposed;

  /// Returns the cached [GerakNode] for [name], creating it with [rest] on first use.
  ///
  /// Stage-cached nodes are owned and disposed by [GerakStage.dispose]. For transient
  /// widget-owned nodes that leave when a widget unmounts, use `GerakOwner`.
  ///
  /// Throws a [StateError] if this stage has been disposed.
  GerakNode node(String name, {Pose rest = const {}}) {
    if (_disposed) {
      throw StateError('GerakStage: stage is disposed');
    }
    return _nodes.putIfAbsent(name, () => GerakNode(name: name, rest: rest));
  }

  /// Returns the cached [PausableTime] for [name], creating it via [Engine.pausableTime] with
  /// [running] on first use.
  ///
  /// Throws a [StateError] if this stage has been disposed.
  PausableTime pausable(String name, {bool running = true}) {
    if (_disposed) {
      throw StateError('GerakStage: stage is disposed');
    }
    return _pausables.putIfAbsent(
      name,
      () => engine.pausableTime(running: running),
    );
  }

  /// Disposes [engine], stops the owned [FrameClock] (if any), disposes all cached [GerakNode]s,
  /// and clears the stage caches.
  ///
  /// Safe to call multiple times, and safe if [engine] or its writer was already disposed.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (!engine.disposed) {
      engine.dispose();
    }
    final ownedClock = clock;
    if (_ownsClock && ownedClock is FrameClock) {
      ownedClock.stop();
    }
    for (final node in _nodes.values) {
      node.dispose();
    }
    _nodes.clear();
    _pausables.clear();
  }
}

/// Provides a [GerakStage] to descendant widgets via [InheritedWidget].
class GerakStageScope extends InheritedWidget {
  /// The stage exposed to descendants of this scope.
  final GerakStage stage;

  /// Creates a [GerakStageScope] that provides [stage] to [child].
  const GerakStageScope({super.key, required this.stage, required super.child});

  /// Returns the nearest [GerakStage] above [context].
  ///
  /// Throws a [FlutterError] if no [GerakStageScope] exists above [context].
  static GerakStage of(BuildContext context) {
    final stage = maybeOf(context);
    if (stage == null) {
      throw FlutterError(
        'GerakStageScope.of: no GerakStageScope above this context',
      );
    }
    return stage;
  }

  /// Returns the nearest [GerakStage] above [context], or `null` if none exists.
  static GerakStage? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GerakStageScope>()?.stage;

  @override
  bool updateShouldNotify(GerakStageScope oldWidget) =>
      !identical(oldWidget.stage, stage);
}
