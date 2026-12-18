import 'package:flutter/widgets.dart';

import 'page_swipe.dart';

/// A transparent [PageRoute] whose transition is driven by its own [animation] value rather than
/// a widget transition: [onRoute] follows the animation as it plays or a finger swipes it
/// ([HandSwipe]), [onGone] runs once it finishes closing, [onRemoved] runs if the navigator
/// removes the route without playing its reverse animation (e.g. under a closing checkout), and
/// [onDispose] runs after the route's widgets have unmounted.
abstract class StageRoute extends PageRoute<void> with HandSwipe<void> {
  bool _gone = false;

  StageRoute({super.settings});

  /// Called with the route's animation value (0 shut, 1 open) as it moves.
  void onRoute(double t);

  /// Called once when the route finishes its reverse animation (`AnimationStatus.dismissed`).
  void onGone();

  /// Called from [dispose] if the route was removed before [onGone] ever ran.
  void onRemoved() => onGone();

  /// Called from [dispose] after [super.dispose] has unmounted the route's widgets.
  void onDispose() {}

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  void install() {
    super.install();
    animation!
      ..addListener(_moved)
      ..addStatusListener(_status);
  }

  // While offstage, Hero measures the new page with the animation at 1 for a frame: not where the
  // page is, so the stage keeps the last real value.
  void _moved() {
    if (!offstage) onRoute(animation!.value);
  }

  void _status(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !_gone) {
      _gone = true;
      onGone();
    }
  }

  @override
  void dispose() {
    animation
      ?..removeListener(_moved)
      ..removeStatusListener(_status);
    super.dispose();
    if (!_gone) {
      _gone = true;
      onRemoved();
    }
    onDispose();
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
