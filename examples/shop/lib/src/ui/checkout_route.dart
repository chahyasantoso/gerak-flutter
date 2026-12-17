import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/checkout.dart';
import '../motion/checkout_motion.dart';
import '../motion/checkout_stage.dart';
import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';
import 'checkout_screen.dart';
import 'page_swipe.dart';

/// The checkout in the screen's list of pages.
class CheckoutRoutePage extends Page<void> {
  /// Reduced motion: the page opens and closes in a short fade.
  final bool calm;

  const CheckoutRoutePage({required this.calm})
    : super(key: const ValueKey<String>('checkout'), name: 'checkout');

  @override
  Route<void> createRoute(BuildContext context) =>
      CheckoutRoute(page: this, stage: context.read<ShopStage>().checkout);
}

/// The checkout's route. As the sack's, it draws no transition of its own: its animation is the
/// gerak value `route` the checkout moves by. It is see-through, over the sack's page. A finger
/// drags it back by hand from its first step ([HandSwipe]); on a later step the phone's back
/// gesture is a back, a step back.
class CheckoutRoute extends PageRoute<void> with HandSwipe<void> {
  final CheckoutStage stage;

  CheckoutRoute({required CheckoutRoutePage page, required this.stage})
    : super(settings: page);

  CheckoutRoutePage get _page => settings as CheckoutRoutePage;

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration =>
      Duration(milliseconds: _page.calm ? checkoutCalmMs : checkoutOpenMs);

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: _page.calm ? checkoutCalmMs : checkoutCloseMs);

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
    if (!offstage) stage.routeTo(animation!.value);
  }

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
  ) => BackGesture(
    route: this,
    takes: () {
      final checkout = context.read<ShopController>().state.checkout;
      return checkout != null &&
          checkout.step == CheckoutStep.delivery &&
          !checkout.scanning &&
          !checkout.placing &&
          checkout.order == null;
    },
    child: CheckoutScreen(route: this),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
