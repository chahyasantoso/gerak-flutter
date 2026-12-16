import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/catalogue.dart';
import '../motion/product_motion.dart';
import '../motion/product_stage.dart';
import '../motion/shop_stage.dart';
import 'product_screen.dart';

/// The product page of [toy] in the screen's list of pages.
class ProductRoutePage extends Page<void> {
  final Toy toy;

  /// Reduced motion: the page opens and closes in a short fade.
  final bool calm;

  ProductRoutePage({required this.toy, required this.calm})
    : super(key: ValueKey<String>('product ${toy.id}'), name: 'product');

  @override
  Route<void> createRoute(BuildContext context) =>
      ProductRoute(page: this, stage: context.read<ShopStage>().product);
}

/// The product page's route. It draws no transition of its own: its animation is the gerak value
/// `route` the stage moves everything by, the toy's hop, the shelf's sink and the sheet's rise. It
/// is see-through, so the shop and its 3D stage show behind it.
///
/// A swipe from the screen's left edge drags it back by hand; let go past halfway, or with a
/// flick, and it closes, or else it springs open again.
class ProductRoute extends PageRoute<void> {
  final ProductStage stage;

  ProductRoute({required ProductRoutePage page, required this.stage})
    : super(settings: page);

  ProductRoutePage get _page => settings as ProductRoutePage;

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => Duration(
    milliseconds: (_page.calm ? productCalmMs : productOpenMs).round(),
  );

  @override
  Duration get reverseTransitionDuration => Duration(
    milliseconds: (_page.calm ? productCalmMs : productCloseMs).round(),
  );

  @override
  void install() {
    super.install();
    animation!
      ..addListener(_moved)
      ..addStatusListener(_status);
  }

  void _moved() => stage.routeTo(animation!.value);

  void _status(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) stage.gone();
  }

  @override
  void dispose() {
    animation
      ?..removeListener(_moved)
      ..removeStatusListener(_status);
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => ProductScreen(toy: _page.toy, route: this);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;

  /// A swipe from the left edge starts.
  void swipeStart() {
    if (!isCurrent) return;
    navigator?.didStartUserGesture();
  }

  /// The finger moved [share] of the screen's width to the right.
  void swipeBy(double share) {
    final controller = this.controller;
    if (controller == null || !navigator!.userGestureInProgress) return;
    // Never quite 0 by hand, so the route is not taken for closed while the finger is down.
    controller.value = (controller.value - share).clamp(0.001, 1.0);
  }

  /// The finger let go at [speed] screen widths a second, to the right.
  void swipeEnd(double speed) {
    final controller = this.controller;
    final navigator = this.navigator;
    if (controller == null || navigator == null) return;
    if (!navigator.userGestureInProgress) return;
    final closing = speed > 1 || (speed > -1 && controller.value < 0.5);
    if (closing) {
      // Pops it, which reverses its animation from here and tells the screen it is gone.
      if (isCurrent) navigator.pop();
    } else {
      controller.forward();
    }
    if (controller.isAnimating) {
      late final AnimationStatusListener done;
      done = (_) {
        navigator.didStopUserGesture();
        controller.removeStatusListener(done);
      };
      controller.addStatusListener(done);
    } else {
      navigator.didStopUserGesture();
    }
  }
}
