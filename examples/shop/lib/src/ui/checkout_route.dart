import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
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
      CheckoutRoute(page: this, shop: context.read<ShopStage>());
}

/// The checkout's route: owns a route-scoped [CheckoutStage] (and its [OrderStage]) claimed from
/// [shop] and disposes it automatically once the route unmounts.
class CheckoutRoute extends GerakPageRoute<void> with HandSwipe<void> {
  final ShopStage shop;
  late final CheckoutStage stage;

  CheckoutRoute({required CheckoutRoutePage page, required this.shop})
    : super(settings: page) {
    stage = shop.claimCheckout();
  }

  CheckoutRoutePage get _page => settings as CheckoutRoutePage;

  @override
  Duration get transitionDuration =>
      Duration(milliseconds: _page.calm ? checkoutCalmMs : checkoutOpenMs);

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: _page.calm ? checkoutCalmMs : checkoutCloseMs);

  @override
  void onRoute(double t) => stage.routeTo(t);

  @override
  void onGone() => shop.markCheckoutGone(stage);

  @override
  void onDispose() => shop.disposeCheckout(stage);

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
    child: CheckoutScreen(route: this, stage: stage),
  );
}
