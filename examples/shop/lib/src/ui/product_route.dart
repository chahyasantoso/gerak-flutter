import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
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

/// The product page's route: its animation drives the toy's hop, the shelf's sink and the sheet's
/// rise on [stage]. If removed without a reverse animation (e.g. under a closing checkout),
/// [onRemoved] snaps the product stage straight back to the shelf.
class ProductRoute extends GerakPageRoute<void> with HandSwipe<void> {
  final ProductStage stage;

  ProductRoute({required ProductRoutePage page, required this.stage})
    : super(settings: page);

  ProductRoutePage get _page => settings as ProductRoutePage;

  @override
  Duration get transitionDuration => Duration(
    milliseconds: (_page.calm ? productCalmMs : productOpenMs).round(),
  );

  @override
  Duration get reverseTransitionDuration => Duration(
    milliseconds: (_page.calm ? productCalmMs : productCloseMs).round(),
  );

  @override
  void onRoute(double t) => stage.routeTo(t);

  @override
  void onGone() => stage.gone();

  @override
  void onRemoved() => stage.snapGone();

  @override
  TickerFuture didPush() {
    final future = super.didPush();
    if (!_page.calm) _flyText(reverse: false);
    return future;
  }

  @override
  bool didPop(void result) {
    final popped = super.didPop(result);
    if (popped && !_page.calm) _flyText(reverse: true);
    return popped;
  }

  void _flyText({required bool reverse}) {
    final navContext = navigator?.context;
    final anim = animation;
    if (navContext == null || anim == null) return;
    final flights = RouteFlight.of(navContext);
    flights.fly(
      'name ${_page.toy.id}',
      animation: anim,
      reverse: reverse,
      arcHeight: 16,
    );
    flights.fly(
      'price ${_page.toy.id}',
      animation: anim,
      reverse: reverse,
      arcHeight: 16,
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => BackGesture(
    route: this,
    child: ProductScreen(toy: _page.toy, route: this),
  );
}
