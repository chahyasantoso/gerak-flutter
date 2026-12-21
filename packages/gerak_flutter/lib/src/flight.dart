import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart'
    show
        Ease,
        SpringOptions,
        spring,
        springDamping,
        springLanding,
        springStiffness;

import 'owner.dart';
import 'widget.dart';

/// The lifecycle state of an active [RouteFlight] flight.
sealed class FlightState {
  /// Base constructor for [FlightState] variants.
  const FlightState();
}

/// The flight has started and is waiting for its destination [FlightSpot] to
/// mount and lay out.
final class LocatingFlight extends FlightState {
  /// Creates a locating flight state.
  const LocatingFlight();

  @override
  bool operator ==(Object other) => other is LocatingFlight;

  @override
  int get hashCode => (LocatingFlight).hashCode;

  @override
  String toString() => 'LocatingFlight()';
}

/// The flight is running on elapsed time over [ms] milliseconds.
final class TimedFlight extends FlightState {
  /// Configured duration of the flight in milliseconds.
  final double ms;

  /// Creates a timed flight state lasting [ms] milliseconds.
  const TimedFlight({required this.ms});

  @override
  bool operator ==(Object other) => other is TimedFlight && other.ms == ms;

  @override
  int get hashCode => Object.hash(TimedFlight, ms);

  @override
  String toString() => 'TimedFlight(ms: $ms)';
}

/// The flight is driven directly by a route [Animation], optionally smoothed
/// through a spring.
final class ScrubbedFlight extends FlightState {
  /// Whether the current route transition direction is reversed (popping or
  /// swiping back).
  final bool reverse;

  /// Whether the route progress is spring-smoothed via `engine.smooth`.
  final bool smoothed;

  /// Creates a scrubbed flight state.
  const ScrubbedFlight({required this.reverse, required this.smoothed});

  @override
  bool operator ==(Object other) =>
      other is ScrubbedFlight &&
      other.reverse == reverse &&
      other.smoothed == smoothed;

  @override
  int get hashCode => Object.hash(ScrubbedFlight, reverse, smoothed);

  @override
  String toString() => 'ScrubbedFlight(reverse: $reverse, smoothed: $smoothed)';
}

/// The flight has been retargeted mid-flight and is springing continuously to
/// its new destination with perceptual duration [ms] milliseconds.
final class RetargetingFlight extends FlightState {
  /// Configured perceptual duration in milliseconds for the retarget spring.
  final double ms;

  /// Creates a retargeting flight state.
  const RetargetingFlight({required this.ms});

  @override
  bool operator ==(Object other) =>
      other is RetargetingFlight && other.ms == ms;

  @override
  int get hashCode => Object.hash(RetargetingFlight, ms);

  @override
  String toString() => 'RetargetingFlight(ms: $ms)';
}

/// The flight has reached its destination and is awaiting post-frame cleanup
/// so the destination [FlightSpot] can reveal itself seamlessly.
final class LandedFlight extends FlightState {
  /// Creates a landed flight state.
  const LandedFlight();

  @override
  bool operator ==(Object other) => other is LandedFlight;

  @override
  int get hashCode => (LandedFlight).hashCode;

  @override
  String toString() => 'LandedFlight()';
}

/// A layer above a `Navigator` where a widget flies from one page to another, as an album cover
/// flies from a grid to its page and back, run by gerak on [engine].
///
/// Put it above the navigator, as `MaterialApp(builder: (context, child) => RouteFlight(engine:
/// engine, child: child!))`, mark the two places with a [FlightSpot] of the same tag, one on each
/// page, then call [RouteFlightState.fly] just before you push or pop:
///
/// ```dart
/// RouteFlight.of(context).fly('cover 3');
/// Navigator.of(context).push(albumRoute(3));
/// ```
///
/// Pass a route's [Animation] (or [ModalRoute] via `route`, with `reverse: true` when popping or
/// swiping back) to scrub the flight by route progress instead of elapsed time, so edge swipes and
/// predictive back drive the flight directly with the finger. Add [stiffness] and/or [damping] to
/// trail the route animation on a spring and wait for the spring to settle before landing.
///
/// The flyer leaves from where the spot on the page you are on is drawn, and lands where the spot
/// on the new page is drawn, following it as the page slides in. Both spots hide their child while
/// it flies, so it is seen once, and show it again the frame after it lands.
class RouteFlight extends StatefulWidget {
  /// The engine that runs the flights.
  final Engine<Object?> engine;

  /// The navigator, or whatever holds the pages.
  final Widget child;

  const RouteFlight({super.key, required this.engine, required this.child});

  /// The nearest layer above [context].
  static RouteFlightState of(BuildContext context) {
    final state = context.findAncestorStateOfType<RouteFlightState>();
    if (state == null) {
      throw FlutterError('RouteFlight.of: no RouteFlight above this context');
    }
    return state;
  }

  @override
  State<RouteFlight> createState() => RouteFlightState();
}

/// The state of a [RouteFlight], which starts and retargets flights.
class RouteFlightState extends State<RouteFlight> with GerakOwner<RouteFlight> {
  final _spots = <_FlightSpotState>[];
  final _flights = <Object, _Flight>{};

  /// Whether a flight with [tag] is under way.
  bool isFlying(Object tag) => _flights.containsKey(tag);

  /// The current lifecycle state of the flight with [tag], or `null` when no
  /// flight with [tag] is tracked.
  FlightState? flightState(Object tag) => _flights[tag]?.state;

  bool _hidesSpot(Object tag) {
    if (_flights.containsKey(tag)) return true;
    for (final flight in _flights.values) {
      if (flight.targetTag == tag) return true;
    }
    return false;
  }

  // A route's didPush and didPop run while a Navigator with pages builds, and this widget is
  // above it, not under it: it may not be marked to build then. So, as Hero does, show the change
  // once that frame is done; the spot stays drawn where it is until the flyer shows.
  void _whenNotBuilding(VoidCallback show) {
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      show();
      return;
    }
    binding.addPostFrameCallback((_) {
      if (mounted) show();
    });
    binding.ensureVisualUpdate();
  }

  /// Flies the child of the [FlightSpot] tagged [tag] on the page you are on to the spot of the
  /// same tag on the page that is current after your push or pop, either over [ms] or scrubbed by
  /// [animation] (or [route]'s animation, with `reverse: true` when popping/swiping back so
  /// `1 -> 0` maps to `0 -> 1` progress), along an arc [arcHeight] px high (0 for a straight line).
  ///
  /// Passing [route] identifies the pushing (`reverse: false`) or popping/swiping (`reverse: true`)
  /// route unambiguously regardless of when `Navigator` flips `ModalRoute.isCurrent`.
  ///
  /// When [animation] (or [route]) is set and [spring], [stiffness], or [damping] is given, the
  /// route progress is smoothed through `engine.smooth`, and the flight waits for the spring to
  /// settle after the route finishes before landing. Explicit [stiffness] and [damping] values
  /// override the corresponding fields on [spring].
  ///
  /// If a flight for [tag] is already active:
  /// - When reversing on the same [route] or [animation], the live scrubbed flight continues
  ///   seamlessly in reverse without recreating its element.
  /// - Otherwise, the live flight is retargeted continuously (preserving position and velocity)
  ///   to the new destination spot.
  ///
  /// [flyer] builds what flies, the destination spot's child when null. Completes when it has
  /// landed, at once when no spot fits.
  Future<void> fly(
    Object tag, {
    double ms = 450,
    double arcHeight = 0,
    Ease? ease,
    Animation<double>? animation,
    ModalRoute<dynamic>? route,
    bool reverse = false,
    double? stiffness,
    double? damping,
    SpringOptions? spring,
    WidgetBuilder? flyer,
  }) async {
    final anim = animation ?? route?.animation;
    final existing = _flights[tag];

    if (existing != null && !existing.isActive) {
      _flights.remove(tag);
      _cleanupFlight(existing);
    } else if (existing != null) {
      // Case 1: Same-route / same-animation scrubbed reversal without landing or recreating.
      final sameRoute = route != null && identical(existing.route, route);
      final sameAnim = route == null && identical(existing.animation, anim);
      final isScrubCapable =
          existing.state is LocatingFlight || existing.state is ScrubbedFlight;
      if (anim != null && isScrubCapable && (sameRoute || sameAnim)) {
        existing.currentReverse = reverse;
        if (existing.state is ScrubbedFlight) {
          existing.state = ScrubbedFlight(
            reverse: reverse,
            smoothed: existing.smoothed,
          );
        }
        return existing.done.future;
      }

      // Case 2: Retarget the active flight continuously without landing or recreating.
      return _retargetFromFly(
        tag,
        existing,
        ms: ms,
        arcHeight: arcHeight,
        animation: anim,
        route: route,
        reverse: reverse,
        stiffness: stiffness,
        damping: damping,
        spring: spring,
        flyer: flyer,
      );
    }

    final from = _findFrom(
      tag,
      animation: anim,
      route: route,
      reverse: reverse,
    );
    final layerBox = context.findRenderObject() as RenderBox?;
    final fromRect = from == null || layerBox == null
        ? null
        : from.rectIn(layerBox);
    if (fromRect == null || fromRect.isEmpty) return;

    final smoothed = stiffness != null || damping != null || spring != null;
    final element = own(widget.engine, const {
      'x': 0,
      'y': 0,
      'scaleX': 1,
      'scaleY': 1,
    }, name: 'flight $tag');
    final flight = _Flight(
      element: element,
      from: fromRect,
      child: flyer?.call(from!.context) ?? from!.widget.child,
      onLanded: (f) => _landed(tag, f),
      route: route,
      animation: anim,
      originalReverse: reverse,
      smoothed: smoothed,
    );
    final gen = flight.generation;
    _flights[tag] = flight;
    _whenNotBuilding(() {
      setState(() {});
      _notifySpots(tag);
    });

    // On pop/swipe the destination spot is already mounted; on push it builds a frame later.
    var to = _findTo(
      tag,
      from: from!,
      animation: anim,
      route: route,
      reverse: reverse,
    );
    for (var frame = 0; frame < 30 && mounted && to == null; frame += 1) {
      await SchedulerBinding.instance.endOfFrame;
      if (!identical(_flights[tag], flight) || flight.generation != gen) {
        return flight.done.future;
      }
      to = _findTo(
        tag,
        from: from,
        animation: anim,
        route: route,
        reverse: reverse,
      );
    }
    if (!identical(_flights[tag], flight) || flight.generation != gen) {
      return flight.done.future;
    }
    if (to == null || !mounted) {
      flight.land();
      return flight.done.future;
    }
    final land = to;
    if (flyer == null) {
      flight.child = land.widget.child;
      _whenNotBuilding(() => setState(() {}));
    }

    final readTo = _trackSpot(land, fallback: fromRect);

    if (anim != null) {
      _runScrubbed(
        flight,
        gen,
        anim: anim,
        readTo: readTo,
        arcHeight: arcHeight,
        ease: ease,
        smoothed: smoothed,
        stiffness: stiffness,
        damping: damping,
        spring: spring,
      );
      return flight.done.future;
    }

    flight.state = TimedFlight(ms: ms);
    final params = _FlightParams(
      from: fromRect,
      to: readTo,
      ms: ms,
      arcHeight: arcHeight,
      ease: ease,
      smoothed: false,
      onEnd: () {
        if (flight.generation == gen) flight.land();
      },
    );
    element.run(_flightMove, params);
    return flight.done.future;
  }

  /// Seamlessly retargets an active flight for [tag] to a different [FlightSpot] ([toTag]) or an
  /// explicit destination [toRect] (in this [RouteFlight]'s local coordinate space), preserving
  /// the flyer's current drawn rect and velocity with a continuous spring.
  ///
  /// Exactly one of [toTag] or [toRect] must be provided; throws an [ArgumentError] otherwise.
  /// Returns immediately when no active flight for [tag] exists.
  ///
  /// The retarget spring uses [spring] when provided, or [stiffness] / [damping] when either is
  /// given (overriding the corresponding fields on [spring] when combined), or
  /// `SpringOptions.feel(ms: ms)` by default. Optional [arcHeight] lifts the path symmetrically
  /// along a half-sine arc that is zero at both endpoints.
  Future<void> retarget(
    Object tag, {
    Object? toTag,
    Rect? toRect,
    double ms = 450,
    double arcHeight = 0,
    SpringOptions? spring,
    double? stiffness,
    double? damping,
    WidgetBuilder? flyer,
  }) {
    if ((toTag == null) == (toRect == null)) {
      throw ArgumentError(
        'RouteFlightState.retarget: provide exactly one of toTag or toRect.',
      );
    }
    final existing = _flights[tag];
    if (existing == null || !existing.isActive) {
      return Future<void>.value();
    }
    return _retargetFlight(
      tag,
      existing,
      toTag: toTag,
      toRect: toRect,
      ms: ms,
      arcHeight: arcHeight,
      spring: spring,
      stiffness: stiffness,
      damping: damping,
      flyer: flyer,
    );
  }

  Future<void> _retargetFromFly(
    Object tag,
    _Flight existing, {
    required double ms,
    required double arcHeight,
    required Animation<double>? animation,
    required ModalRoute<dynamic>? route,
    required bool reverse,
    required double? stiffness,
    required double? damping,
    required SpringOptions? spring,
    required WidgetBuilder? flyer,
  }) async {
    final gen = ++existing.generation;
    existing.detach?.call();
    existing.detach = null;
    existing.route = route;
    existing.animation = animation;
    existing.currentReverse = reverse;
    existing.state = RetargetingFlight(ms: ms);
    _setTargetTag(tag, existing, null);

    final from = _findFrom(
      tag,
      animation: animation,
      route: route,
      reverse: reverse,
    );
    var to = _findTo(
      tag,
      from: from,
      animation: animation,
      route: route,
      reverse: reverse,
    );
    for (var frame = 0; frame < 30 && mounted && to == null; frame += 1) {
      await SchedulerBinding.instance.endOfFrame;
      if (!identical(_flights[tag], existing) || existing.generation != gen) {
        return existing.done.future;
      }
      to = _findTo(
        tag,
        from: from,
        animation: animation,
        route: route,
        reverse: reverse,
      );
    }
    if (!identical(_flights[tag], existing) || existing.generation != gen) {
      return existing.done.future;
    }
    if (to == null || !mounted) {
      existing.land();
      return existing.done.future;
    }

    final land = to;
    final nextChild = flyer?.call(land.context) ?? land.widget.child;
    if (flyer != null || !identical(existing.child, nextChild)) {
      existing.child = nextChild;
      _whenNotBuilding(() => setState(() {}));
    }

    _runRetargetMove(
      existing,
      gen,
      readTo: _trackSpot(land, fallback: existing.from),
      ms: ms,
      arcHeight: arcHeight,
      spring: spring,
      stiffness: stiffness,
      damping: damping,
    );
    return existing.done.future;
  }

  Future<void> _retargetFlight(
    Object tag,
    _Flight existing, {
    required Object? toTag,
    required Rect? toRect,
    required double ms,
    required double arcHeight,
    required SpringOptions? spring,
    required double? stiffness,
    required double? damping,
    required WidgetBuilder? flyer,
  }) async {
    final gen = ++existing.generation;
    existing.detach?.call();
    existing.detach = null;
    existing.route = null;
    existing.animation = null;
    existing.state = RetargetingFlight(ms: ms);

    if (toRect != null) {
      _setTargetTag(tag, existing, null);
      if (flyer != null) {
        existing.child = flyer(context);
        _whenNotBuilding(() => setState(() {}));
      }
      _runRetargetMove(
        existing,
        gen,
        readTo: () => toRect,
        ms: ms,
        arcHeight: arcHeight,
        spring: spring,
        stiffness: stiffness,
        damping: damping,
      );
      return existing.done.future;
    }

    final targetTag = toTag!;
    _setTargetTag(tag, existing, targetTag == tag ? null : targetTag);

    var to = _findSpotByTag(targetTag);
    for (var frame = 0; frame < 30 && mounted && to == null; frame += 1) {
      await SchedulerBinding.instance.endOfFrame;
      if (!identical(_flights[tag], existing) || existing.generation != gen) {
        return existing.done.future;
      }
      to = _findSpotByTag(targetTag);
    }
    if (!identical(_flights[tag], existing) || existing.generation != gen) {
      return existing.done.future;
    }
    if (to == null || !mounted) {
      existing.land();
      return existing.done.future;
    }

    final land = to;
    final nextChild = flyer?.call(land.context) ?? land.widget.child;
    if (flyer != null || !identical(existing.child, nextChild)) {
      existing.child = nextChild;
      _whenNotBuilding(() => setState(() {}));
    }

    _runRetargetMove(
      existing,
      gen,
      readTo: _trackSpot(land, fallback: existing.from),
      ms: ms,
      arcHeight: arcHeight,
      spring: spring,
      stiffness: stiffness,
      damping: damping,
    );
    return existing.done.future;
  }

  void _runScrubbed(
    _Flight flight,
    int gen, {
    required Animation<double> anim,
    required Rect Function() readTo,
    required double arcHeight,
    required Ease? ease,
    required bool smoothed,
    required double? stiffness,
    required double? damping,
    required SpringOptions? spring,
  }) {
    flight.state = ScrubbedFlight(
      reverse: flight.currentReverse,
      smoothed: smoothed,
    );
    double progressOf(double v) =>
        (flight.originalReverse ? 1.0 - v : v).clamp(0.0, 1.0);
    final initial = progressOf(anim.value);
    final raw = widget.engine.value(initial);
    final Signal signal = smoothed
        ? widget.engine.smooth(
            raw,
            stiffness: stiffness,
            damping: damping,
            spring: spring,
          )
        : raw;
    final params = _FlightParams(
      from: flight.from,
      to: readTo,
      ms: 1.0,
      arcHeight: arcHeight,
      ease: ease,
      smoothed: smoothed,
      onEnd: () {},
    );
    flight.element.run(_scrubFlightMove, params, time: signal);

    var routeDone = false;
    var target = initial;
    var prev = initial;
    void Function()? stopWatch;

    void maybeLand() {
      if (flight.done.isCompleted || flight.generation != gen) return;
      if (!smoothed) {
        flight.land();
        return;
      }
      final current = signal.current;
      if ((current - target).abs() < 0.002 && (current - prev).abs() < 0.001) {
        flight.land();
      }
    }

    if (smoothed) {
      stopWatch = widget.engine.watch(signal, (value) {
        if (flight.generation != gen) return;
        final settled =
            (value - target).abs() < 0.002 && (value - prev).abs() < 0.001;
        prev = value;
        if (routeDone && settled) flight.land();
      });
    }

    void onTick() {
      if (flight.done.isCompleted || flight.generation != gen) return;
      final next = progressOf(anim.value);
      target = next;
      raw.set(next);
    }

    void onStatus(AnimationStatus status) {
      if (flight.done.isCompleted || flight.generation != gen) return;
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        target = progressOf(anim.value);
        raw.set(target);
        routeDone = true;
        maybeLand();
      } else {
        routeDone = false;
      }
    }

    flight.detach = () {
      stopWatch?.call();
      stopWatch = null;
      anim
        ..removeListener(onTick)
        ..removeStatusListener(onStatus);
    };
    anim
      ..addListener(onTick)
      ..addStatusListener(onStatus);
    final alreadyDone = flight.currentReverse
        ? anim.status == AnimationStatus.dismissed
        : anim.status == AnimationStatus.completed;
    if (alreadyDone) {
      routeDone = true;
      target = progressOf(anim.value);
      raw.set(target);
      maybeLand();
    }
  }

  void _runRetargetMove(
    _Flight flight,
    int gen, {
    required Rect Function() readTo,
    required double ms,
    required double arcHeight,
    required SpringOptions? spring,
    required double? stiffness,
    required double? damping,
  }) {
    final springOptions = _resolveRetargetSpring(
      ms: ms,
      spring: spring,
      stiffness: stiffness,
      damping: damping,
    );
    final params = _RetargetFlightParams(
      from: flight.from,
      to: readTo,
      spring: springOptions,
      arcHeight: arcHeight,
      onEnd: () {
        if (flight.generation == gen) flight.land();
      },
    );
    flight.element.run(_retargetFlightMove, params);
  }

  Rect Function() _trackSpot(_FlightSpotState land, {required Rect fallback}) {
    var lastTo = fallback;
    return () {
      if (mounted && land.mounted) {
        final box = context.findRenderObject() as RenderBox?;
        final next = box == null ? null : land.rectIn(box);
        if (next != null) lastTo = next;
      }
      return lastTo;
    };
  }

  void _setTargetTag(Object tag, _Flight flight, Object? nextTargetTag) {
    final prev = flight.targetTag;
    if (prev == nextTargetTag) return;
    flight.targetTag = nextTargetTag;
    _whenNotBuilding(() {
      if (prev != null && prev != tag) _notifySpots(prev);
      if (nextTargetTag != null && nextTargetTag != tag) {
        _notifySpots(nextTargetTag);
      }
    });
  }

  void _cleanupFlight(_Flight flight) {
    if (flight.cleanedUp) return;
    flight.cleanedUp = true;
    flight.detach?.call();
    flight.detach = null;
    flight.element.remove();
  }

  void _landed(Object tag, _Flight flight) {
    final removedCurrent = identical(_flights[tag], flight);
    if (removedCurrent) {
      _flights.remove(tag);
    }
    final targetTag = flight.targetTag;
    flight.targetTag = null;
    _cleanupFlight(flight);
    if (mounted) setState(() {});
    if (removedCurrent) {
      _notifySpots(tag);
      if (targetTag != null && targetTag != tag) {
        _notifySpots(targetTag);
      }
    }
  }

  _FlightSpotState? _findFrom(
    Object tag, {
    required Animation<double>? animation,
    required ModalRoute<dynamic>? route,
    required bool reverse,
  }) {
    if (route != null) {
      return _spotWhere(
        tag,
        (r) => reverse ? identical(r, route) : !identical(r, route),
      );
    }
    if (animation != null) {
      return _spotWhere(tag, (r) => r != null && !r.isCurrent) ??
          _spotWhere(tag, (r) => r == null || r.isCurrent);
    }
    return _spotWhere(tag, (r) => r == null || r.isCurrent);
  }

  _FlightSpotState? _findTo(
    Object tag, {
    _FlightSpotState? from,
    required Animation<double>? animation,
    required ModalRoute<dynamic>? route,
    required bool reverse,
  }) {
    if (route != null) {
      return _spotWhere(
        tag,
        (r) => reverse ? !identical(r, route) : identical(r, route),
        other: from,
      );
    }
    return _spotWhere(tag, (r) => r == null || r.isCurrent, other: from) ??
        (animation != null && reverse
            ? _spotWhere(tag, (_) => true, other: from)
            : null);
  }

  _FlightSpotState? _findSpotByTag(Object tag) =>
      _spotWhere(tag, (r) => r == null || r.isCurrent) ??
      _spotWhere(tag, (_) => true);

  _FlightSpotState? _spotWhere(
    Object tag,
    bool Function(ModalRoute<dynamic>? route) match, {
    _FlightSpotState? other,
  }) {
    for (final spot in _spots.reversed) {
      if (spot.widget.tag != tag || identical(spot, other) || !spot.mounted) {
        continue;
      }
      final box = spot.context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      if (!match(ModalRoute.of(spot.context))) continue;
      return spot;
    }
    return null;
  }

  void _notifySpots(Object tag) {
    for (final spot in _spots) {
      if (spot.widget.tag == tag) spot.refresh();
    }
  }

  @override
  void dispose() {
    for (final flight in _flights.values) {
      flight.detach?.call();
      flight.detach = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      for (final flight in _flights.values)
        Positioned.fromRect(
          key: ObjectKey(flight),
          rect: flight.from,
          child: IgnorePointer(
            child: Moved(
              node: flight.element.gerakNode,
              alignment: Alignment.topLeft,
              child: flight.child,
            ),
          ),
        ),
    ],
  );
}

final class _Flight {
  final GerakElement<Object?> element;
  final Rect from;
  Widget child;
  final void Function(_Flight flight) onLanded;
  final done = Completer<void>();
  ModalRoute<dynamic>? route;
  Animation<double>? animation;
  final bool originalReverse;
  bool currentReverse;
  final bool smoothed;
  int generation = 0;
  FlightState state = const LocatingFlight();
  Object? targetTag;
  bool cleanedUp = false;
  void Function()? detach;

  _Flight({
    required this.element,
    required this.from,
    required this.child,
    required this.onLanded,
    required this.route,
    required this.animation,
    required this.originalReverse,
    required this.smoothed,
  }) : currentReverse = originalReverse;

  bool get isActive => !done.isCompleted && state is! LandedFlight;

  void land() {
    if (done.isCompleted) return;
    state = const LandedFlight();
    done.complete();
    detach?.call();
    detach = null;
    // After this frame is drawn, so the flyer is seen at the spot until the spot shows itself.
    SchedulerBinding.instance.addPostFrameCallback((_) => onLanded(this));
    SchedulerBinding.instance.scheduleFrame();
  }
}

final class _FlightParams {
  final Rect from;

  /// Where the destination is drawn now, holding the last known rect if it unmounts.
  final Rect Function() to;
  final double ms;
  final double arcHeight;
  final Ease? ease;
  final bool smoothed;
  final void Function() onEnd;
  const _FlightParams({
    required this.from,
    required this.to,
    required this.ms,
    required this.arcHeight,
    required this.ease,
    required this.smoothed,
    required this.onEnd,
  });
}

final class _RetargetFlightParams {
  final Rect from;

  /// Where the destination is drawn now, holding the last known rect if it unmounts.
  final Rect Function() to;
  final SpringOptions spring;
  final double arcHeight;
  final void Function() onEnd;
  const _RetargetFlightParams({
    required this.from,
    required this.to,
    required this.spring,
    required this.arcHeight,
    required this.onEnd,
  });
}

SpringOptions _resolveRetargetSpring({
  required double ms,
  SpringOptions? spring,
  double? stiffness,
  double? damping,
}) {
  if (stiffness != null || damping != null) {
    return SpringOptions(
      stiffness: stiffness ?? spring?.stiffness ?? springStiffness,
      damping: damping ?? spring?.damping ?? springDamping,
    );
  }
  return spring ?? SpringOptions.feel(ms: ms);
}

const _flightKeys = ['x', 'y', 'scaleX', 'scaleY'];

double _flightIdentity(String key) =>
    (key == 'scaleX' || key == 'scaleY') ? 1.0 : 0.0;

Pose _targetPose(Rect from, Rect to) => {
  'x': to.left - from.left,
  'y': to.top - from.top,
  'scaleX': from.width == 0 ? 1.0 : math.max(0.01, to.width / from.width),
  'scaleY': from.height == 0 ? 1.0 : math.max(0.01, to.height / from.height),
};

Pose _poseAt(double u, _FlightParams p) {
  final to = p.to();
  final e = p.ease?.call(u) ?? (p.smoothed ? u : _cubicInOut(u));
  final r = Rect.lerp(p.from, to, e)!;
  final lift = p.arcHeight * math.sin(math.pi * u.clamp(0.0, 1.0));
  return {
    'x': r.left - p.from.left,
    'y': r.top - p.from.top - lift,
    'scaleX': p.from.width == 0 ? 1 : math.max(0.01, r.width / p.from.width),
    'scaleY': p.from.height == 0 ? 1 : math.max(0.01, r.height / p.from.height),
  };
}

/// From the source rect to where the destination is drawn now, as an offset and scale of a box
/// laid out at the source rect, so it follows a page that is still sliding in.
final _flightMove = Move<_FlightParams>((t, _, p, _) {
  if (t >= p.ms) p.onEnd();
  if (t > p.ms + 1) return null;
  return _poseAt((t / p.ms).clamp(0.0, 1.0), p);
}, name: 'flight');

/// Scrubbed variant driven directly by a route's [Animation] (or spring-smoothed signal).
final _scrubFlightMove = Move<_FlightParams>(
  (t, _, p, _) => _poseAt(p.smoothed ? t : t.clamp(0.0, 1.0), p),
  name: 'flight',
);

/// Velocity-preserving spring move for mid-flight retargeting, anchored to the original source
/// rect so layout never jumps.
final _retargetFlightMove = Move<_RetargetFlightParams>((t, start, p, _) {
  final target = _targetPose(p.from, p.to());
  if (start.calm) {
    if (t >= 1) {
      p.onEnd();
      return null;
    }
    return target;
  }
  var end = 0.0;
  for (final key in _flightKeys) {
    final offset = (start.pose[key] ?? _flightIdentity(key)) - target[key]!;
    end = math.max(end, springLanding(offset, start.speed[key] ?? 0, p.spring));
  }
  if (end == 0) {
    if (t >= 1) {
      p.onEnd();
      return null;
    }
    return target;
  }
  if (t >= end) p.onEnd();
  if (t > end + 1) return null;
  if (t >= end) return target;
  final seconds = t / 1000;
  final lift = p.arcHeight * math.sin(math.pi * (t / end).clamp(0.0, 1.0));
  final Pose pose = {};
  for (final key in _flightKeys) {
    final goal = target[key]!;
    final offset = (start.pose[key] ?? _flightIdentity(key)) - goal;
    var value =
        goal + spring(offset, start.speed[key] ?? 0, seconds, p.spring).offset;
    if (key == 'y') {
      value -= lift;
    } else if (key == 'scaleX' || key == 'scaleY') {
      value = math.max(0.01, value);
    }
    pose[key] = value;
  }
  return pose;
}, name: 'flight');

double _cubicInOut(double u) =>
    u < 0.5 ? 4 * u * u * u : 1 - math.pow(-2 * u + 2, 3) / 2;

/// A place on a page that a [RouteFlight] flight leaves from or lands at, by [tag]. Give the
/// spot on each page the same tag. While a flight with its tag is under way, it keeps its room
/// but hides its child.
class FlightSpot extends StatefulWidget {
  /// Pairs the spots a flight goes between.
  final Object tag;

  final Widget child;

  const FlightSpot({super.key, required this.tag, required this.child});

  @override
  State<FlightSpot> createState() => _FlightSpotState();
}

class _FlightSpotState extends State<FlightSpot> {
  RouteFlightState? _layer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final layer = context.findAncestorStateOfType<RouteFlightState>();
    if (!identical(layer, _layer)) {
      _layer?._spots.remove(this);
      _layer = layer?.._spots.add(this);
    }
  }

  @override
  void dispose() {
    _layer?._spots.remove(this);
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  /// Where this spot is drawn, in [layer]'s coordinates.
  Rect? rectIn(RenderBox layer) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(layer),
      Offset.zero & box.size,
    );
  }

  @override
  Widget build(BuildContext context) => Visibility.maintain(
    visible: !(_layer?._hidesSpot(widget.tag) ?? false),
    child: widget.child,
  );
}
