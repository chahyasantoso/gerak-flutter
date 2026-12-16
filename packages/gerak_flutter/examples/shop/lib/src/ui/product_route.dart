import 'package:flutter/services.dart';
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
/// flick, and it closes, or else it springs open again. On a phone that keeps that edge for its
/// own back gesture, as Android's gesture navigation does, that gesture drags it instead
/// ([ProductBackGesture]).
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
  ) => ProductBackGesture(
    route: this,
    child: ProductScreen(toy: _page.toy, route: this),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;

  /// A drag back by hand starts: a swipe from the left edge, or the phone's own back gesture.
  /// False when the page is not the one on top, as while it closes.
  bool swipeStart() {
    if (!isCurrent) return false;
    navigator?.didStartUserGesture();
    return true;
  }

  /// The finger moved [share] of the screen's width to the right.
  void swipeBy(double share) {
    final controller = this.controller;
    if (controller == null) return;
    _swipeTo(controller.value - share);
  }

  /// The phone's back gesture is [progress] of the way along, from 0 to 1.
  void swipeTo(double progress) => _swipeTo(1 - progress);

  void _swipeTo(double value) {
    final controller = this.controller;
    if (controller == null || navigator?.userGestureInProgress != true) return;
    // Never quite 0 by hand, so the route is not taken for closed while the finger is down.
    controller.value = value.clamp(0.001, 1.0);
  }

  /// The finger let go at [speed] screen widths a second, to the right: past halfway, or with a
  /// flick, the page closes, or else it springs open again.
  void swipeEnd(double speed) {
    final controller = this.controller;
    if (controller == null) return;
    swipeSettle(close: speed > 1 || (speed > -1 && controller.value < 0.5));
  }

  /// The drag by hand ends: the page closes from where it is, or springs open again.
  void swipeSettle({required bool close}) {
    final controller = this.controller;
    final navigator = this.navigator;
    if (controller == null || navigator == null) return;
    if (!navigator.userGestureInProgress) return;
    if (close) {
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

/// Android's back gesture over the product page: predictive back, on Android 14 and later with
/// `android:enableOnBackInvokedCallback` in the manifest. The page follows the finger, as the edge
/// swipe makes it do, closes when the phone commits the gesture, and springs open again when the
/// finger lets go short. A back button has no finger to follow: it is left to the screen's
/// [WidgetsBindingObserver.didPopRoute], which closes the page at once.
class ProductBackGesture extends StatefulWidget {
  final ProductRoute route;
  final Widget child;

  const ProductBackGesture({
    super.key,
    required this.route,
    required this.child,
  });

  @override
  State<ProductBackGesture> createState() => _ProductBackGestureState();
}

class _ProductBackGestureState extends State<ProductBackGesture>
    with WidgetsBindingObserver {
  /// Whether this page took the gesture that is going on.
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.touchOffset == null) return false;
    return _dragging = widget.route.swipeStart();
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (_dragging) widget.route.swipeTo(backEvent.progress);
  }

  @override
  void handleCommitBackGesture() => _end(close: true);

  @override
  void handleCancelBackGesture() => _end(close: false);

  void _end({required bool close}) {
    if (!_dragging) return;
    _dragging = false;
    widget.route.swipeSettle(close: close);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
