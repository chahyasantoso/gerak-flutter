import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/catalogue.dart';
import '../motion/product_motion.dart';
import '../motion/product_stage.dart';
import '../motion/shop_stage.dart';
import 'page_swipe.dart';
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
/// A finger drags it back by hand ([HandSwipe]): a swipe from the screen's left edge, or on a
/// phone that keeps that edge for its own back gesture, as Android's gesture navigation does, that
/// gesture ([BackGesture]).
class ProductRoute extends PageRoute<void> with HandSwipe<void> {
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
    child: ProductScreen(toy: _page.toy, route: this),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
