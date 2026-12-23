import 'dart:math' as math;

import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Direction, Engine, MotionPolicy, Value;

import 'route_motion.dart';
import 'stage.dart';
import 'transform.dart';

double _clamp01(double v) => v.isNaN ? 0 : v.clamp(0.0, 1.0);

/// Route-driven [Value]s in [0, 1] from a Flutter [ModalRoute], with crossing listeners and a
/// [stop]. Made by [routeValue].
///
/// Works with any Flutter route—`MaterialPageRoute`, `showModalBottomSheet`, [PageRouteBuilder],
/// or [GerakPageRoute]—so a page's gerak motion can follow the route's entrance, exit, and
/// covering transitions directly.
final class RouteValue {
  /// The route's own animation in [0, 1]: 0 shut, 1 open. Ignores offstage Hero measurement
  /// frames so the motion keeps its real value.
  final Value value;

  /// The route's secondary animation in [0, 1]: 0 uncovered, 1 covered by another route pushed
  /// on top of it.
  final Value secondary;

  final Engine<Object?> _engine;
  final ModalRoute<Object?> _route;
  final Animation<double>? _animation;
  final Animation<double>? _secondaryAnimation;
  final Set<void Function()> _stops = {};
  double _current;
  double _currentSecondary;
  bool _stopped = false;

  RouteValue._(
    this._engine,
    this._route,
    this._current,
    this._currentSecondary,
    Value? value,
    Value? secondary,
  ) : _animation = _route.animation,
      _secondaryAnimation = _route.secondaryAnimation,
      value = _bound(_engine, value, _current),
      secondary = _bound(_engine, secondary, _currentSecondary) {
    _animation?.addListener(_onAnimation);
    _secondaryAnimation?.addListener(_onSecondary);
  }

  // The app's own value, set to the route's number at once, or a new one.
  static Value _bound(Engine<Object?> engine, Value? given, double now) {
    if (given == null) return engine.value(now);
    given.set(now, jump: true);
    return given;
  }

  void _onAnimation() {
    if (_stopped || _route.offstage) return;
    final next = _clamp01(_animation!.value);
    if (next == _current) return;
    _current = next;
    value.set(next);
  }

  void _onSecondary() {
    if (_stopped) return;
    final next = _clamp01(_secondaryAnimation!.value);
    if (next == _currentSecondary) return;
    _currentSecondary = next;
    secondary.set(next);
  }

  /// Calls [listener] with [Direction.forward] when [value] goes from below [at] to [at] or
  /// above, and [Direction.back] the other way; never at creation. Returns its unsubscribe.
  void Function() cross(
    double at,
    void Function(Direction direction) listener,
  ) => _cross(value, at, listener);

  /// Calls [listener] with [Direction.forward] when [secondary] goes from below [at] to [at] or
  /// above, and [Direction.back] the other way; never at creation. Returns its unsubscribe.
  void Function() crossSecondary(
    double at,
    void Function(Direction direction) listener,
  ) => _cross(secondary, at, listener);

  void Function() _cross(
    Value target,
    double at,
    void Function(Direction direction) listener,
  ) {
    if (_stopped) return () {};
    final off = _engine.cross(target, at, listener);
    late final void Function() stop;
    stop = () {
      _stops.remove(stop);
      off();
    };
    _stops.add(stop);
    return stop;
  }

  /// Stops listening to the route's animations and removes every crossing listener; [value] and
  /// [secondary] keep their last numbers. Call it from `State.dispose`.
  void stop() {
    if (_stopped) return;
    _stopped = true;
    _animation?.removeListener(_onAnimation);
    _secondaryAnimation?.removeListener(_onSecondary);
    for (final off in [..._stops]) {
      off();
    }
    _stops.clear();
  }
}

/// Drives engine [Value]s in [0, 1] from [route]'s `animation` and `secondaryAnimation`.
///
/// Use it inside any route (`MaterialPageRoute`, `showModalBottomSheet`, [PageRouteBuilder], or
/// [GerakPageRoute]) by passing `ModalRoute.of(context)!`, typically in `didChangeDependencies`,
/// and calling [RouteValue.stop] in `dispose`.
///
/// Pass [value] (and [secondary]) to drive values of the app's own instead of new ones: motion
/// built once against `engine.value(0)`, say in a stage, follows whichever route is bound to it.
/// A bottom sheet binds its route on open, which sets the value to the route's number at once,
/// and [RouteValue.stop] on close unbinds it, leaving the value at its last number. The scene
/// check can set the same value with a plain number.
RouteValue routeValue(
  Engine<Object?> engine,
  ModalRoute<Object?> route, {
  Value? value,
  Value? secondary,
}) {
  final primary = route.offstage
      ? 0.0
      : _clamp01(route.animation?.value ?? 1.0);
  final secondaryNow = _clamp01(route.secondaryAnimation?.value ?? 0.0);
  return RouteValue._(engine, route, primary, secondaryNow, value, secondary);
}

/// A [PageRoute] whose transition is driven by gerak through its own [animation] value rather than
/// a widget transition wrapper: [onRoute] follows the animation as it plays or a gesture drags it,
/// [onSecondary] follows a route pushed over it, [onShown] runs each time the open animation
/// finishes (`AnimationStatus.completed`), [onGone] runs once the reverse animation finishes
/// (`AnimationStatus.dismissed`), [onRemoved] runs if the navigator removes the route before
/// [onGone] ever ran (such as `popUntil` or declarative `Navigator.pages`), and [onDispose] runs
/// after the route's widgets have unmounted.
///
/// The page is built while the transition stands still, and the transition runs evenly from the
/// frame after it, see [waitsForPage].
///
/// Pass callbacks directly for standalone use, or subclass and override [onRoute], [onShown],
/// [onGone], [onRemoved], [onDispose], and [buildPage] for custom routes.
class GerakPageRoute<T> extends PageRoute<T> {
  final WidgetBuilder? _builder;
  final RouteMotion? _motion;
  final Engine<Object?>? _engine;
  final MotionPolicy? _policy;
  final Duration _transitionDuration;
  final Duration _reverseTransitionDuration;
  final bool _opaque;
  final Color? _barrierColor;
  final String? _barrierLabel;
  final bool _maintainState;
  final bool _waitsForPage;
  final void Function(double t)? _onRoute;
  final void Function(double t)? _onSecondary;
  final VoidCallback? _onShown;
  final VoidCallback? _onGone;
  final VoidCallback? _onRemoved;
  final VoidCallback? _onDispose;
  bool _gone = false;

  /// A route that draws [builder]'s page with an optional [motion] transition preset, or with no
  /// transition wrapper when [motion] is null so gerak can move it directly.
  ///
  /// When [transitionDuration] is omitted, it defaults to [RouteMotion.duration] if [motion] is
  /// provided, or 300 ms otherwise. When [reverseTransitionDuration] is omitted, it defaults to
  /// [transitionDuration], [RouteMotion.reverseDuration], or 300 ms.
  ///
  /// When [motion] is provided, reduced motion is resolved from [policy], then [engine]'s policy
  /// (or the nearest [GerakStageScope]'s engine), and finally
  /// [MediaQuery.maybeDisableAnimationsOf]. [opaque] false keeps the page under it drawn. The
  /// callbacks are those of the methods with the same names; a subclass overrides the methods
  /// instead.
  GerakPageRoute({
    super.settings,
    this._builder,
    this._motion,
    this._engine,
    this._policy,
    Duration? transitionDuration,
    Duration? reverseTransitionDuration,
    this._opaque = false,
    this._barrierColor,
    this._barrierLabel,
    this._maintainState = true,
    this._waitsForPage = true,
    this._onRoute,
    this._onSecondary,
    this._onShown,
    this._onGone,
    this._onRemoved,
    this._onDispose,
  }) : _transitionDuration =
           transitionDuration ??
           _motion?.duration ??
           const Duration(milliseconds: 300),
       _reverseTransitionDuration =
           reverseTransitionDuration ??
           transitionDuration ??
           _motion?.reverseDuration ??
           const Duration(milliseconds: 300);

  /// The declarative transition preset applied in [buildTransitions], or `null` for a raw route.
  RouteMotion? get motion => _motion;

  /// Called with the route's animation value (0 shut, 1 open) as it moves, ignoring offstage Hero
  /// measurement frames.
  void onRoute(double t) => _onRoute?.call(t);

  /// Called with the route's secondary animation value (0 uncovered, 1 covered) as another route
  /// pushes or pops over it.
  void onSecondary(double t) => _onSecondary?.call(t);

  /// Called when the route finishes opening (`AnimationStatus.completed`): once after the push,
  /// and again whenever a drag back by hand lets go short and the page springs open, so a trip
  /// can drop its stand-ins once the page has landed.
  void onShown() => _onShown?.call();

  /// Called once when the route finishes its reverse animation (`AnimationStatus.dismissed`).
  void onGone() => _onGone?.call();

  /// Called from [dispose] if the route was removed before [onGone] ever ran. Defaults to calling
  /// [onGone].
  void onRemoved() {
    final fn = _onRemoved;
    if (fn != null) {
      fn();
    } else {
      onGone();
    }
  }

  /// Called from [dispose] after `super.dispose()` has unmounted the route's widgets.
  void onDispose() => _onDispose?.call();

  @override
  Duration get transitionDuration => _transitionDuration;

  @override
  Duration get reverseTransitionDuration => _reverseTransitionDuration;

  @override
  bool get opaque => _opaque;

  @override
  Color? get barrierColor => _barrierColor;

  @override
  String? get barrierLabel => _barrierLabel;

  @override
  bool get maintainState => _maintainState;

  /// Whether the opening starts once the page is up. Building a page can take longer than a frame,
  /// and Flutter counts that time as part of the opening, so it would set off in one slow frame and
  /// jump on the next. Past 150 ms the opening waits no longer and catches up.
  bool get waitsForPage => _waitsForPage;

  @override
  Simulation? createSimulation({required bool forward}) {
    // A simulation would skip Flutter's own shortening of animations that the system turned off.
    if (!forward ||
        !waitsForPage ||
        transitionDuration <= Duration.zero ||
        SemanticsBinding.instance.disableAnimations) {
      return super.createSimulation(forward: forward);
    }
    return _OpenOnceBuilt(transitionDuration.inMicroseconds / 1e6);
  }

  @override
  void install() {
    super.install();
    animation!
      ..addListener(_moved)
      ..addStatusListener(_status);
    secondaryAnimation?.addListener(_secondaryMoved);
  }

  // While offstage, Hero measures the new page with the animation at 1 for a frame: not where the
  // page is, so listeners keep the last real value.
  void _moved() {
    if (!offstage) onRoute(animation!.value);
  }

  void _secondaryMoved() {
    onSecondary(secondaryAnimation!.value);
  }

  void _status(AnimationStatus status) {
    // Hero's offstage measuring frame reports the page complete before it has moved at all.
    if (status == AnimationStatus.completed && !_gone && !offstage) {
      onShown();
    } else if (status == AnimationStatus.dismissed && !_gone) {
      _gone = true;
      onGone();
    }
  }

  @override
  void dispose() {
    animation
      ?..removeListener(_moved)
      ..removeStatusListener(_status);
    secondaryAnimation?.removeListener(_secondaryMoved);
    super.dispose();
    if (!_gone) {
      _gone = true;
      onRemoved();
    }
    onDispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final builder = _builder;
    if (builder == null) {
      throw StateError('GerakPageRoute: pass a builder or override buildPage');
    }
    return builder(context);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final motion = _motion;
    if (motion == null) return child;
    return _GerakRouteMotionTransition(
      motion: motion,
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      engine: _engine,
      policy: _policy,
      child: child,
    );
  }
}

/// Goes evenly from 0 to 1 in [seconds], counted from the first frame after the one it starts in.
final class _OpenOnceBuilt extends Simulation {
  final double seconds;

  _OpenOnceBuilt(this.seconds);

  /// How far the first step goes, a short frame, however long the page took to build.
  static const _firstStep = 1 / 120;

  /// The longest a page is waited for.
  static const _longest = 0.15;

  double? _waited;

  double _since(double time) {
    if (time <= 0) return 0;
    final waited = _waited ??= (time - _firstStep).clamp(0.0, _longest);
    return math.max(0, time - waited);
  }

  @override
  double x(double time) => (_since(time) / seconds).clamp(0.0, 1.0);

  @override
  double dx(double time) => isDone(time) ? 0 : 1 / seconds;

  @override
  bool isDone(double time) => _since(time) >= seconds;
}

class _GerakRouteMotionTransition extends StatefulWidget {
  final RouteMotion motion;
  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Engine<Object?>? engine;
  final MotionPolicy? policy;
  final Widget child;

  const _GerakRouteMotionTransition({
    required this.motion,
    required this.animation,
    required this.secondaryAnimation,
    required this.engine,
    required this.policy,
    required this.child,
  });

  @override
  State<_GerakRouteMotionTransition> createState() =>
      _GerakRouteMotionTransitionState();
}

class _GerakRouteMotionTransitionState
    extends State<_GerakRouteMotionTransition> {
  late Listenable _listenable;

  @override
  void initState() {
    super.initState();
    _listenable = Listenable.merge([
      widget.animation,
      widget.secondaryAnimation,
    ]);
  }

  @override
  void didUpdateWidget(_GerakRouteMotionTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.animation, widget.animation) ||
        !identical(oldWidget.secondaryAnimation, widget.secondaryAnimation)) {
      _listenable = Listenable.merge([
        widget.animation,
        widget.secondaryAnimation,
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final resolvedEngine =
        widget.engine ?? GerakStageScope.maybeOf(context)?.engine;
    final calm =
        (widget.policy ?? resolvedEngine?.policy)?.isReduced ??
        MediaQuery.maybeDisableAnimationsOf(context) ??
        false;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.hasBoundedWidth && constraints.hasBoundedHeight
            ? constraints.biggest
            : MediaQuery.sizeOf(context);
        return AnimatedBuilder(
          animation: _listenable,
          child: widget.child,
          builder: (context, child) {
            final frame = widget.motion.evaluate(
              open: widget.animation.value,
              secondary: widget.secondaryAnimation.value,
              viewportSize: size,
              calm: calm,
              dragged:
                  Navigator.maybeOf(context)?.userGestureInProgress ?? false,
            );

            final matrix = poseTransform(frame.pose) ?? Matrix4.identity();
            final opacity = _clamp01(frame.pose['opacity'] ?? 1.0);
            final hasRadius = frame.borderRadius > 0;
            final radius = hasRadius
                ? BorderRadius.circular(frame.borderRadius)
                : BorderRadius.zero;
            final isCovered = widget.secondaryAnimation.value > 0;
            final backScrimOpacity = isCovered ? 0.0 : frame.scrimOpacity;
            final frontScrimOpacity = isCovered ? frame.scrimOpacity : 0.0;

            return Stack(
              fit: StackFit.passthrough,
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: backScrimOpacity > 0
                          ? frame.scrimColor.withValues(alpha: backScrimOpacity)
                          : const Color(0x00000000),
                    ),
                  ),
                ),
                Transform(
                  alignment: Alignment.center,
                  transform: matrix,
                  child: Opacity(
                    opacity: opacity,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: hasRadius ? radius : null,
                        boxShadow: frame.shadows,
                      ),
                      child: ClipRRect(
                        borderRadius: radius,
                        clipBehavior: hasRadius ? Clip.antiAlias : Clip.none,
                        child: child!,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: frontScrimOpacity > 0
                          ? frame.scrimColor.withValues(
                              alpha: frontScrimOpacity,
                            )
                          : const Color(0x00000000),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
