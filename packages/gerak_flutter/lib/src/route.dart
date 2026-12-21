import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Direction, Engine, Value;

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
  return RouteValue._(
    engine,
    route,
    primary,
    secondaryNow,
    value,
    secondary,
  );
}

/// A [PageRoute] whose transition is driven by gerak through its own [animation] value rather than
/// a widget transition wrapper: [onRoute] follows the animation as it plays or a gesture drags it,
/// [onSecondary] follows a route pushed over it, [onShown] runs each time the open animation
/// finishes (`AnimationStatus.completed`), [onGone] runs once the reverse animation finishes
/// (`AnimationStatus.dismissed`), [onRemoved] runs if the navigator removes the route before
/// [onGone] ever ran (such as `popUntil` or declarative `Navigator.pages`), and [onDispose] runs
/// after the route's widgets have unmounted.
///
/// Pass callbacks directly for standalone use, or subclass and override [onRoute], [onShown],
/// [onGone], [onRemoved], [onDispose], and [buildPage] for custom routes.
class GerakPageRoute<T> extends PageRoute<T> {
  final WidgetBuilder? _builder;
  final Duration _transitionDuration;
  final Duration _reverseTransitionDuration;
  final bool _opaque;
  final Color? _barrierColor;
  final String? _barrierLabel;
  final bool _maintainState;
  final void Function(double t)? _onRoute;
  final void Function(double t)? _onSecondary;
  final VoidCallback? _onShown;
  final VoidCallback? _onGone;
  final VoidCallback? _onRemoved;
  final VoidCallback? _onDispose;
  bool _gone = false;

  /// A route that draws [builder]'s page with no transition of its own, for gerak to move.
  /// [transitionDuration] is how long the route's animation takes to open, and
  /// [reverseTransitionDuration], the same by default, to close. [opaque] false keeps the page
  /// under it drawn. The callbacks are those of the methods with the same names; a subclass
  /// overrides the methods instead.
  GerakPageRoute({
    super.settings,
    WidgetBuilder? builder,
    Duration transitionDuration = const Duration(milliseconds: 300),
    Duration? reverseTransitionDuration,
    bool opaque = false,
    Color? barrierColor,
    String? barrierLabel,
    bool maintainState = true,
    void Function(double t)? onRoute,
    void Function(double t)? onSecondary,
    VoidCallback? onShown,
    VoidCallback? onGone,
    VoidCallback? onRemoved,
    VoidCallback? onDispose,
  }) : _builder = builder,
       _transitionDuration = transitionDuration,
       _reverseTransitionDuration =
           reverseTransitionDuration ?? transitionDuration,
       _opaque = opaque,
       _barrierColor = barrierColor,
       _barrierLabel = barrierLabel,
       _maintainState = maintainState,
       _onRoute = onRoute,
       _onSecondary = onSecondary,
       _onShown = onShown,
       _onGone = onGone,
       _onRemoved = onRemoved,
       _onDispose = onDispose;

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
      throw StateError(
        'GerakPageRoute: pass a builder or override buildPage',
      );
    }
    return builder(context);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
