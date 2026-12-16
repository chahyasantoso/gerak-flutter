import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/catalogue.dart';
import '../motion/product_parts.dart' show labelCount;
import '../motion/product_stage.dart';
import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';
import 'blueprint_painter.dart';
import 'look.dart';
import 'parts/colour_dots.dart';
import 'parts/rolling_price.dart';
import 'product_route.dart';
import 'top_bar.dart' show CartButton;

/// The product page's name and price, in its header and as they fly there from the card.
TextStyle productNameStyle(ShopLook look) => TextStyle(
  fontSize: headerNameSize,
  fontWeight: FontWeight.w800,
  color: look.ink,
  height: 1.15,
);

TextStyle productPriceStyle(ShopLook look) => TextStyle(
  fontSize: headerPriceSize,
  fontWeight: FontWeight.w800,
  color: look.ink,
  height: 1.15,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// A toy's product page, over the shop's 3D stage: the toy stands on its turntable in the window
/// at the top, where a drag turns it, and labels point at its features. The sheet below scrolls
/// through its colours, sizes, features, its inside and a turn round; the bar at its foot adds it
/// to the bag.
class ProductScreen extends StatefulWidget {
  final Toy toy;
  final ProductRoute route;

  const ProductScreen({super.key, required this.toy, required this.route});

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _insideKey = GlobalKey();
  final GlobalKey _nameKey = GlobalKey();
  final GlobalKey _priceKey = GlobalKey();
  final GlobalKey _dotsKey = GlobalKey();

  // Whether the colour dots show below the header, so they can fly back to the card.
  final ValueNotifier<bool> _dotsShown = ValueNotifier(true);
  late final ShopStage _stage;
  late final ScrollValue _inside;
  late final void Function() _stopInside;

  ProductStage get _product => _stage.product;
  Toy get _toy => widget.toy;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>();
    _inside = scrollValue(
      _stage.engine,
      _scroll,
      section: _insideKey,
      span: ScrollSpan.pass,
    );
    _stopInside = _stage.engine.watch(_inside.value, _product.inside);
    _scroll.addListener(_scrolled);
    _product.onLeaving = _aimBack;
    // Once laid out, the name and price aim at where the header shows them.
    WidgetsBinding.instance.addPostFrameCallback((_) => _aim());
  }

  @override
  void dispose() {
    _scroll.removeListener(_scrolled);
    if (_product.onLeaving == _aimBack) _product.onLeaving = null;
    _stopInside();
    _inside.stop();
    _scroll.dispose();
    _dotsShown.dispose();
    super.dispose();
  }

  void _scrolled() {
    _product.shrinkHeader(
      _scroll.offset / (_Header.maxHeight - _Header.minHeight),
    );
    final layout = _product.layout;
    final dots = _dotsKey.currentContext?.findRenderObject();
    if (layout == null || dots is! RenderBox || !dots.attached) return;
    final header = math.max(
      _Header.maxHeight - _scroll.offset,
      _Header.minHeight,
    );
    _dotsShown.value =
        dots.localToGlobal(Offset.zero).dy >= layout.sheetTop + header - 2;
  }

  void _aim() {
    if (!mounted) return;
    final layout = _product.layout;
    // From the sheet's own place, not where it is on its way up.
    final name = place(_product.headerName, origin: _product.sheet);
    final price = place(_product.headerPrice, origin: _product.sheet);
    if (layout == null || name == null || price == null) return;
    // A place inside the sheet counts the sheet's own pose, which has it well down still.
    final top = Offset(0, layout.sheetTop - (_product.sheet.pose['y'] ?? 0));
    _product.aim(name: top + name, price: top + price);
  }

  /// As the page starts to close, the name and price aim again, at the header as it shows now: a
  /// shrunk header's name sits left in its box and its price right, as they scale about there.
  void _aimBack() {
    final layout = _product.layout;
    final name = place(_product.headerName, origin: _product.sheet);
    final price = place(_product.headerPrice, origin: _product.sheet);
    final nameWidth = _nameKey.currentContext?.size?.width;
    final priceWidth = _priceKey.currentContext?.size?.width;
    if (layout == null ||
        name == null ||
        price == null ||
        nameWidth == null ||
        priceWidth == null) {
      return;
    }
    final nameScale = _product.headerName.pose['scale'] ?? 1;
    final priceScale = _product.headerPrice.pose['scale'] ?? 1;
    final top = Offset(0, layout.sheetTop - (_product.sheet.pose['y'] ?? 0));
    _product.aim(
      name: top + name.translate(-nameWidth * (1 - nameScale) / 2, 0),
      price: top + price.translate(priceWidth * (1 - priceScale) / 2, 0),
      nameScale: nameScale,
      priceScale: priceScale,
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final shop = context.read<ShopController>();
    final media = MediaQuery.of(context);
    final layout = productLayout(media.size, media.padding);
    final width = media.size.width;
    return Stack(
      children: [
        // The toy's window: a drag turns the toy and lets it spin on; a tap plays it.
        Positioned.fromRect(
          rect: layout.window,
          child: Semantics(
            label: 'Turn the ${_toy.name}',
            child: GestureDetector(
              key: const ValueKey<String>('toy window'),
              behavior: HitTestBehavior.opaque,
              onTap: () => shop.pick(_toy.id),
              onHorizontalDragStart: (_) => _product.turnStart(),
              onHorizontalDragUpdate: (d) => _product.turnBy(d.delta.dx),
              onHorizontalDragEnd: (d) =>
                  _product.turnEnd(d.velocity.pixelsPerSecond.dx),
            ),
          ),
        ),
        // Each label's chip stands at its node's place, its stem and pin hanging below it down to
        // the spot: the node sits that much higher for a lift.
        for (var i = 0; i < math.min(labelCount, _toy.features.length); i++)
          Positioned(
            left: -_Label.room.width / 2,
            top: -_Label.room.height - _Label.below,
            width: _Label.room.width,
            height: _Label.room.height,
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Moved(
                  node: _product.labels[i],
                  alignment: Alignment.bottomCenter,
                  builder: (context, pose, _) => _Label(
                    _toy.features[i].label,
                    look: look,
                    lift: pose['lift'] ?? 0,
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          top: layout.sheetTop,
          bottom: 0,
          child: Moved(
            node: _product.sheet,
            child: _sheet(context, look, shop, media),
          ),
        ),
        // The left edge: a swipe from it drags the page back. Where the phone keeps that edge for
        // its own back gesture, as Android's gesture navigation does, the edge is left to it, and
        // that gesture drags the page (ProductBackGesture): one finger must not do both.
        if (media.systemGestureInsets.left == 0)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 20,
            child: GestureDetector(
              key: const ValueKey<String>('back edge'),
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (_) => widget.route.swipeStart(),
              onHorizontalDragUpdate: (d) =>
                  widget.route.swipeBy((d.primaryDelta ?? 0) / width),
              onHorizontalDragEnd: (d) =>
                  widget.route.swipeEnd((d.primaryVelocity ?? 0) / width),
              // The phone may take the finger for its own back gesture: the page settles by where
              // it is, and the phone's back, if it comes, closes it.
              onHorizontalDragCancel: () => widget.route.swipeEnd(0),
            ),
          ),
        Positioned(
          left: 16,
          top: media.padding.top + 8,
          child: Moved(
            node: _product.back,
            child: _BackButton(onTap: shop.closeProduct),
          ),
        ),
      ],
    );
  }

  Widget _sheet(
    BuildContext context,
    ShopLook look,
    ShopController shop,
    MediaQueryData media,
  ) {
    final state = context.watch<ShopController>().state;
    final colourway = state.colourwayOf(_toy.id);
    final size = state.sizeOf(_toy.id);
    final price = formatPrice(_toy.priceFor(size));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: look.page,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: look.shadow,
            blurRadius: 18,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: ScrollValueRefresh(
                scroll: [_inside],
                child: CustomScrollView(
                  key: const ValueKey<String>('product sheet'),
                  controller: _scroll,
                  slivers: [
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _Header(
                        toy: _toy,
                        price: price,
                        look: look,
                        product: _product,
                        nameKey: _nameKey,
                        priceKey: _priceKey,
                      ),
                    ),
                    _section(
                      look,
                      'Colour · ${_toy.colourways[colourway].name}',
                      Align(
                        alignment: Alignment.centerLeft,
                        // The dots fly back to the card only from where they show: once
                        // scrolled up under the header, they stay, and the card's fade in.
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _dotsShown,
                          builder: (context, shown, hero) =>
                              HeroMode(enabled: shown, child: hero!),
                          child: Hero(
                            tag: dotsTag(_toy.id),
                            transitionOnUserGestures: true,
                            flightShuttleBuilder: spinningDots(
                              _product.dotsFlight,
                            ),
                            child: ColourDots(
                              key: _dotsKey,
                              colourways: _toy.colourways,
                              size: 30,
                              chosen: colourway,
                              onChoose: shop.chooseColourway,
                            ),
                          ),
                        ),
                      ),
                    ),
                    _section(
                      look,
                      'Size',
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final (i, choice) in _toy.sizes.indexed)
                            _Choice(
                              key: ValueKey<String>('size $i'),
                              label: choice.extra == 0
                                  ? choice.name
                                  : '${choice.name} +${formatPrice(choice.extra)}',
                              chosen: i == size,
                              look: look,
                              onTap: () => shop.chooseSize(i),
                            ),
                        ],
                      ),
                    ),
                    _section(
                      look,
                      'What it does',
                      Column(
                        children: [
                          for (final (i, feature) in _toy.features.indexed)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _FeatureCard(
                                key: ValueKey<String>('feature $i'),
                                number: i + 1,
                                feature: feature,
                                chosen: state.feature == i,
                                look: look,
                                onTap: () => shop.showFeature(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: KeyedSubtree(
                        key: _insideKey,
                        child: _sectionBox(
                          look,
                          'Inside',
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Scroll on, and its parts come apart on the turntable.',
                                style: TextStyle(fontSize: 13, color: look.dim),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 220,
                                width: double.infinity,
                                child: CustomPaint(
                                  painter: BlueprintPainter(
                                    _product.blueprint,
                                    night: look.night,
                                    text: DefaultTextStyle.of(context).style,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    _section(
                      look,
                      'Take a turn',
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Play it once round on its turntable, or scrub through the turn.',
                            style: TextStyle(fontSize: 13, color: look.dim),
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Scrubber(timeline: _product.tour),
                          ),
                        ],
                      ),
                    ),
                    // Room to scroll the last section up past the middle.
                    SliverToBoxAdapter(
                      child: SizedBox(height: media.size.height * 0.25),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _BagBar(
            price: price,
            look: look,
            bottom: math.max(media.padding.bottom, 12),
            onAdd: shop.addToBag,
          ),
        ],
      ),
    );
  }

  Widget _section(ShopLook look, String title, Widget child) =>
      SliverToBoxAdapter(child: _sectionBox(look, title, child));

  Widget _sectionBox(ShopLook look, String title, Widget child) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: look.ink,
          ),
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}

/// The sheet's header: the toy's name and price, and its category and ages under them. It stays
/// at the top as the sheet scrolls, and shrinks: the line under the name fades away and the name
/// and price grow smaller, on a spring.
class _Header extends SliverPersistentHeaderDelegate {
  static const maxHeight = 88.0;
  static const minHeight = 58.0;

  final Toy toy;
  final String price;
  final ShopLook look;
  final ProductStage product;

  /// Keys on the name and price, which measure them as the page starts to close.
  final GlobalKey nameKey;
  final GlobalKey priceKey;

  const _Header({
    required this.toy,
    required this.price,
    required this.look,
    required this.product,
    required this.nameKey,
    required this.priceKey,
  });

  @override
  double get maxExtent => maxHeight;

  @override
  double get minExtent => minHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      ColoredBox(
        color: look.page,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: maxHeight,
            maxHeight: maxHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Moved(
                            node: product.headerName,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              toy.name,
                              key: nameKey,
                              maxLines: 1,
                              style: productNameStyle(look),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Moved(
                        node: product.headerPrice,
                        alignment: Alignment.centerRight,
                        child: RollingPrice(
                          price,
                          key: priceKey,
                          style: productPriceStyle(look),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Moved(
                    node: product.headerSubtitle,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${toy.category.label} · Ages ${toy.ages}',
                      style: TextStyle(fontSize: 13, color: look.dim),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  @override
  bool shouldRebuild(_Header old) =>
      old.toy != toy || old.price != price || old.look != look;
}

/// A label pinned to a spot on the toy: a chip with the feature's name, and below it a stem down
/// to a pin on the spot. The stem and pin are painted outside the chip's box, so the box, which
/// the motion checks see, is the chip alone; a [lift] lengthens the stem, so the chip stands clear
/// of another.
class _Label extends StatelessWidget {
  /// The most room a chip takes.
  static const room = Size(220, 26);

  /// How far below a chip, with no lift, the middle of its pin is.
  static const below = 15.0;

  final String text;
  final ShopLook look;
  final double lift;

  const _Label(this.text, {required this.look, this.lift = 0});

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _Stem(
      length: below - 5 + math.max(lift, 0),
      stem: look.card,
      pin: look.accent,
    ),
    child: SizedBox(
      height: room.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: look.card,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: look.line),
          boxShadow: [
            BoxShadow(
              color: look.shadow,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(
            widthFactor: 1,
            child: Text(
              text,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: look.ink,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A label's stem, [length] px down from the middle of the bottom of its chip, and its pin.
class _Stem extends CustomPainter {
  final double length;
  final Color stem;
  final Color pin;

  const _Stem({required this.length, required this.stem, required this.pin});

  @override
  void paint(Canvas canvas, Size size) {
    final top = Offset(size.width / 2, size.height);
    final end = top.translate(0, length);
    canvas
      ..drawLine(
        top,
        end,
        Paint()
          ..color = stem
          ..strokeWidth = 1.5,
      )
      ..drawCircle(end.translate(0, 5), 5, Paint()..color = stem)
      ..drawCircle(end.translate(0, 5), 3, Paint()..color = pin);
  }

  @override
  bool shouldRepaint(_Stem old) =>
      old.length != length || old.stem != stem || old.pin != pin;
}

class _BackButton extends StatelessWidget {
  final VoidCallback onTap;

  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    return Semantics(
      button: true,
      label: 'Back to the shop',
      child: GestureDetector(
        key: const ValueKey<String>('product back'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 44,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: look.button,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: look.shadow,
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: CustomPaint(painter: _ArrowPainter(look.buttonInk)),
          ),
        ),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  final Color ink;

  const _ArrowPainter(this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawLine(c + const Offset(-7, 0), c + const Offset(7, 0), stroke)
      ..drawPath(
        Path()
          ..moveTo(c.dx - 1, c.dy - 6)
          ..lineTo(c.dx - 7, c.dy)
          ..lineTo(c.dx - 1, c.dy + 6),
        stroke,
      );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.ink != ink;
}

/// A size to choose: a chip, red when chosen.
class _Choice extends StatelessWidget {
  final String label;
  final bool chosen;
  final ShopLook look;
  final VoidCallback onTap;

  const _Choice({
    super.key,
    required this.label,
    required this.chosen,
    required this.look,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: chosen,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: chosen ? look.accent : look.chip,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: chosen ? look.onAccent : look.ink,
            ),
          ),
        ),
      ),
    ),
  );
}

/// One of the toy's features: a tap turns the toy to show it.
class _FeatureCard extends StatelessWidget {
  final int number;
  final ToyFeature feature;
  final bool chosen;
  final ShopLook look;
  final VoidCallback onTap;

  const _FeatureCard({
    super.key,
    required this.number,
    required this.feature,
    required this.chosen,
    required this.look,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: chosen,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: look.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: chosen ? look.accent : look.line,
            width: chosen ? 2 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox.square(
                dimension: 26,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: chosen ? look.accent : look.chip,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '$number',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: chosen ? look.onAccent : look.ink,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      feature.label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: look.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      feature.detail,
                      style: TextStyle(
                        fontSize: 13,
                        color: look.dim,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The bar at the sheet's foot: the bag, with how many toys are in it, and the button that adds
/// this one in the colour and size chosen.
class _BagBar extends StatelessWidget {
  final String price;
  final ShopLook look;
  final double bottom;
  final VoidCallback onAdd;

  const _BagBar({
    required this.price,
    required this.look,
    required this.bottom,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: look.page,
      border: Border(top: BorderSide(color: look.line)),
    ),
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, bottom),
      child: Row(
        children: [
          const CartButton(),
          const SizedBox(width: 14),
          Expanded(
            child: Semantics(
              button: true,
              label: 'Add to bag, $price',
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey<String>('add to bag'),
                behavior: HitTestBehavior.opaque,
                onTap: onAdd,
                child: SizedBox(
                  height: 50,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: look.accent,
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: Center(
                      child: Text(
                        'Add to bag · $price',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: look.onAccent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The card's name and price on their way to the header, over every page.
class FlightLayer extends StatelessWidget {
  const FlightLayer({super.key});

  @override
  Widget build(BuildContext context) {
    final product = context.read<ShopStage>().product;
    return ValueListenableBuilder<Flight?>(
      valueListenable: product.flight,
      builder: (context, flight, _) {
        if (flight == null) return const SizedBox.shrink();
        final look = ShopLook.of(context);
        final state = context.read<ShopController>().state;
        final toy = flight.toy;
        final price = formatPrice(toy.priceFor(state.sizeOf(toy.id)));
        return IgnorePointer(
          child: Stack(
            children: [
              _flyer(
                flight.nameAt,
                product.flyerName,
                Text(toy.name, maxLines: 1, style: productNameStyle(look)),
              ),
              _flyer(
                flight.priceAt,
                product.flyerPrice,
                Text(price, style: productPriceStyle(look)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _flyer(Offset at, GerakNode node, Widget child) => Positioned(
    left: at.dx - 200,
    top: at.dy - 30,
    width: 400,
    height: 60,
    child: Center(
      child: Moved(node: node, child: child),
    ),
  );
}
