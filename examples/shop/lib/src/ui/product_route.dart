import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/catalogue.dart';
import '../motion/product_motion.dart';
import '../motion/product_stage.dart';
import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';
import 'look.dart';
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
  void swipeBy(double share) {
    super.swipeBy(share);
    if (!_page.calm && (animation?.value ?? 1) < 1) {
      _flyText(reverse: true);
    }
  }

  @override
  void swipeTo(double progress) {
    super.swipeTo(progress);
    if (!_page.calm && (animation?.value ?? 1) < 1) {
      _flyText(reverse: true);
    }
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
    const spring = SpringOptions(stiffness: 320, damping: 36);
    flights
      ..fly(
        'name ${_page.toy.id}',
        animation: anim,
        route: this,
        reverse: reverse,
        arcHeight: 60,
        spring: spring,
        flyer: _nameFlyer,
      )
      ..fly(
        'price ${_page.toy.id}',
        animation: anim,
        route: this,
        reverse: reverse,
        arcHeight: 90,
        spring: spring,
        flyer: _priceFlyer,
      );
  }

  // The flyers are made as the flight starts, outside a build, so each reads the look in a
  // Builder of its own: ShopLook.of selects, which only a build may do.
  Widget _nameFlyer(BuildContext _) => Builder(
    builder: (context) => _flyingLine(
      _page.toy.name,
      style: productNameStyle(ShopLook.of(context)),
      alignment: Alignment.centerLeft,
      // Sharp at the card too, where the name is larger than in the header.
      oversample: cardNameSize / headerNameSize,
    ),
  );

  /// A line of text in flight, as a picture that fits the box it flies in.
  Widget _flyingLine(
    String text, {
    required TextStyle style,
    required Alignment alignment,
    double oversample = 1,
  }) => ExcludeSemantics(
    child: FittedBox(
      alignment: alignment,
      child: AsPicture(
        oversample: oversample,
        child: Text(text, maxLines: 1, style: style),
      ),
    ),
  );

  Widget _priceFlyer(BuildContext _) => Builder(
    builder: (context) {
      final size = context.read<ShopController>().state.sizeOf(_page.toy.id);
      return _flyingLine(
        formatPrice(_page.toy.priceFor(size)),
        style: productPriceStyle(ShopLook.of(context)),
        alignment: Alignment.centerRight,
      );
    },
  );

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
