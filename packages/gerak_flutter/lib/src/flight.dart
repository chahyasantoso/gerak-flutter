import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart' show Ease, SpringOptions;

import 'owner.dart';
import 'widget.dart';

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

/// The state of a [RouteFlight], which starts flights.
class RouteFlightState extends State<RouteFlight> with GerakOwner<RouteFlight> {
  final _spots = <_FlightSpotState>[];
  final _flights = <Object, _Flight>{};

  /// Whether a flight with [tag] is under way.
  bool isFlying(Object tag) => _flights.containsKey(tag);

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
    _flights.remove(tag)?.land();
    final anim = animation ?? route?.animation;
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
      onLanded: () => _landed(tag),
    );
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
      if (!identical(_flights[tag], flight)) return flight.done.future;
      to = _findTo(
        tag,
        from: from,
        animation: anim,
        route: route,
        reverse: reverse,
      );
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

    var lastTo = fromRect;
    Rect readTo() {
      if (mounted && land.mounted) {
        final box = context.findRenderObject() as RenderBox?;
        final next = box == null ? null : land.rectIn(box);
        if (next != null) lastTo = next;
      }
      return lastTo;
    }

    if (anim != null) {
      double progressOf(double v) => (reverse ? 1.0 - v : v).clamp(0.0, 1.0);
      final initial = progressOf(anim.value);
      final raw = widget.engine.value(initial);
      final smoothed = stiffness != null || damping != null || spring != null;
      final Signal signal = smoothed
          ? widget.engine.smooth(
              raw,
              stiffness: stiffness,
              damping: damping,
              spring: spring,
            )
          : raw;
      final params = _FlightParams(
        from: fromRect,
        to: readTo,
        ms: 1.0,
        arcHeight: arcHeight,
        ease: ease,
        smoothed: smoothed,
        onEnd: () {},
      );
      element.run(_scrubFlightMove, params, time: signal);

      var routeDone = false;
      var target = initial;
      var prev = initial;
      void Function()? stopWatch;

      void maybeLand() {
        if (flight.done.isCompleted) return;
        if (!smoothed) {
          flight.land();
          return;
        }
        final current = signal.current;
        if ((current - target).abs() < 0.002 &&
            (current - prev).abs() < 0.001) {
          flight.land();
        }
      }

      if (smoothed) {
        stopWatch = widget.engine.watch(signal, (value) {
          final settled =
              (value - target).abs() < 0.002 && (value - prev).abs() < 0.001;
          prev = value;
          if (routeDone && settled) flight.land();
        });
      }

      void onTick() {
        if (flight.done.isCompleted) return;
        final next = progressOf(anim.value);
        target = next;
        raw.set(next);
      }

      void onStatus(AnimationStatus status) {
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
      final alreadyDone = reverse
          ? anim.status == AnimationStatus.dismissed
          : anim.status == AnimationStatus.completed;
      if (alreadyDone) {
        routeDone = true;
        target = progressOf(anim.value);
        raw.set(target);
        maybeLand();
      }
      return flight.done.future;
    }

    final params = _FlightParams(
      from: fromRect,
      to: readTo,
      ms: ms,
      arcHeight: arcHeight,
      ease: ease,
      smoothed: false,
      onEnd: flight.land,
    );
    element.run(_flightMove, params);
    return flight.done.future;
  }

  void _landed(Object tag) {
    final flight = _flights.remove(tag);
    if (flight == null) return;
    flight.detach?.call();
    flight.detach = null;
    flight.element.remove();
    if (mounted) setState(() {});
    _notifySpots(tag);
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
    required _FlightSpotState from,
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
  final void Function() onLanded;
  final done = Completer<void>();
  void Function()? detach;
  _Flight({
    required this.element,
    required this.from,
    required this.child,
    required this.onLanded,
  });

  void land() {
    if (done.isCompleted) return;
    done.complete();
    detach?.call();
    detach = null;
    // After this frame is drawn, so the flyer is seen at the spot until the spot shows itself.
    SchedulerBinding.instance.addPostFrameCallback((_) => onLanded());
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
    visible: !(_layer?.isFlying(widget.tag) ?? false),
    child: widget.child,
  );
}
