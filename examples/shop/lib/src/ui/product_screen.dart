import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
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
import 'parts/back_button.dart';
import 'parts/colour_dots.dart';
import 'parts/rolling_price.dart';
import 'parts/sack_button.dart';
import 'parts/tour_bar.dart';
import 'product_route.dart';
import 'sack_screen.dart' show thumbAsset;
import 'top_bar.dart';
import 'type.dart';

/// The product page's name and price, in its header and as they fly there from the card.
TextStyle productNameStyle(ShopLook look) => TextStyle(
  fontFamily: serif,
  fontSize: headerNameSize,
  fontWeight: FontWeight.w600,
  color: look.ink,
  height: 1.15,
);

TextStyle productPriceStyle(ShopLook look) => TextStyle(
  fontFamily: serif,
  fontSize: headerPriceSize,
  fontWeight: FontWeight.w600,
  color: look.ink,
  height: 1.15,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// A toy's product page, over the shop's 3D stage: the toy stands on its turntable in the window
/// at the top, where a drag turns it, and labels point at its features. The sheet below scrolls
/// through its colours, sizes, features, its inside and a turn round; the bar at its foot adds it
/// to the sack, which stands at the top right as on the shop front.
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
  final GlobalKey _dotsKey = GlobalKey();

  // Whether the colour dots show below the header, so they can fly back to the card.
  final ValueNotifier<bool> _dotsShown = ValueNotifier(true);
  late final ShopStage _stage;
  late final ScrollValue _inside;
  late final void Function() _stopInside;

  ProductStage get _product => _stage.product;
  Toy get _toy => widget.toy;

  // Deferred section gates: on the opening frame only the header and colour dots lay out (name and
  // price fly to the header, dots to colours). In full motion, size/features mount on frame 4 and
  // the below-fold inside/tour sections on frame 5 — both still below the bottom of the screen as
  // the sheet rises, and clear of the frame 2–3 snapshot burst on the shop front and flyers.
  final ValueNotifier<bool> _showChoices = ValueNotifier(false);
  final ValueNotifier<bool> _showMore = ValueNotifier(false);
  int _openFrame = 0;

  void _showLater() {
    if (!mounted) return;
    _openFrame += 1;
    final choicesAt = _product.reduced ? 1 : 3;
    final moreAt = _product.reduced ? 2 : 4;
    if (_openFrame >= choicesAt && !_showChoices.value) {
      _showChoices.value = true;
    }
    if (_openFrame >= moreAt && !_showMore.value) {
      _showMore.value = true;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _showLater());
  }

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _showLater());
  }

  @override
  void dispose() {
    _scroll.removeListener(_scrolled);
    _stopInside();
    _inside.stop();
    _scroll.dispose();
    _dotsShown.dispose();
    _showChoices.dispose();
    _showMore.dispose();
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

  /// "Add to sack": every tap counts, also while a present is still flying into the sack.
  void _addToSack() {
    final shop = context.read<ShopController>();
    final colourway = shop.state.colourwayOf(_toy.id);
    final px = (72 * MediaQuery.devicePixelRatioOf(context)).round();
    precacheImage(
      ResizeImage(
        AssetImage(thumbAsset(_toy.id, colourway)),
        width: px,
        height: px,
      ),
      context,
      onError: (_, _) {},
    );
    shop.addToBag();
  }

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final shop = context.read<ShopController>();
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final layout = productLayout(size, padding);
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
                  // Labels facing away rest part faded while the toy turns: they fade their own
                  // colours, so none costs an offscreen layer on every frame.
                  fadeScope: true,
                  child: _Label(
                    _toy.features[i].label,
                    look: look,
                    node: _product.labels[i],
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
            child: RepaintBoundary(
              child: _sheet(context, look, shop, size, padding),
            ),
          ),
        ),
        // The left edge: a swipe from it drags the page back, where the phone leaves it free.
        EdgeSwipe(
          route: widget.route,
          stripKey: const ValueKey<String>('back edge'),
        ),
        Positioned(
          left: 14,
          top: padding.top + 6,
          child: Moved(
            node: _product.back,
            selfFade: true,
            child: AsPicture(
              node: _product.back,
              bleed: 12,
              child: PageBackButton(
                label: 'Back to the shop',
                buttonKey: const ValueKey<String>('product back'),
                onTap: shop.closeProduct,
              ),
            ),
          ),
        ),
        // Where the shop front's stands, from the page's first frame: the sack stays where it is.
        Positioned(
          right: TopBar.buttonsRight,
          top: padding.top + TopBar.buttonsTop,
          child: const SackButton(
            landing: true,
            buttonKey: ValueKey<String>('product sack'),
          ),
        ),
      ],
    );
  }

  Widget _sheet(
    BuildContext context,
    ShopLook look,
    ShopController shop,
    Size screenSize,
    EdgeInsets padding,
  ) {
    final (:colourway, :size, :selectedFeature) = context
        .select<
          ShopController,
          ({int colourway, int size, int? selectedFeature})
        >(
          (c) => (
            colourway: c.state.colourwayOf(_toy.id),
            size: c.state.sizeOf(_toy.id),
            selectedFeature: c.state.feature,
          ),
        );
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
            child: RepaintBoundary(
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
                      SliverToBoxAdapter(
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _showChoices,
                          builder: (context, shown, _) {
                            if (!shown) return const SizedBox.shrink();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _sectionBox(
                                  look,
                                  'Size',
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      for (final (i, choice)
                                          in _toy.sizes.indexed)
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
                                _sectionBox(
                                  look,
                                  'What it does',
                                  Column(
                                    children: [
                                      for (final (i, feature)
                                          in _toy.features.indexed)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 10,
                                          ),
                                          child: _FeatureCard(
                                            key: ValueKey<String>('feature $i'),
                                            number: i + 1,
                                            feature: feature,
                                            chosen: selectedFeature == i,
                                            look: look,
                                            onTap: () => shop.showFeature(i),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _showMore,
                          builder: (context, shown, _) {
                            if (!shown) return const SizedBox.shrink();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                KeyedSubtree(
                                  key: _insideKey,
                                  child: _sectionBox(
                                    look,
                                    'Inside',
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Scroll on, and its parts come apart on the turntable.',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: look.dim,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        SizedBox(
                                          height: 220,
                                          width: double.infinity,
                                          child: RepaintBoundary(
                                            child: CustomPaint(
                                              painter: BlueprintPainter(
                                                _product.blueprint,
                                                night: look.night,
                                                text: DefaultTextStyle.of(
                                                  context,
                                                ).style,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                _sectionBox(
                                  look,
                                  'Take a turn',
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Play it once round on its turntable, or scrub through the turn.',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: look.dim,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      TourBar(
                                        timeline: _product.tour,
                                        look: look,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      // Room to scroll the last section up past the middle.
                      SliverToBoxAdapter(
                        key: const ValueKey<String>('sheet end'),
                        child: SizedBox(height: screenSize.height * 0.25),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          RepaintBoundary(
            child: _AddBar(
              price: price,
              look: look,
              bottom: math.max(padding.bottom, 12),
              onAdd: _addToSack,
            ),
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
        Label(title, colour: look.ink, header: true),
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

  const _Header({
    required this.toy,
    required this.price,
    required this.look,
    required this.product,
  });

  @override
  double get maxExtent => maxHeight;

  @override
  double get minExtent => minHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      RepaintBoundary(
        child: ColoredBox(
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
                              selfFade: true,
                              child: FlightSpot(
                                tag: 'name ${toy.id}',
                                child: AsPicture(
                                  node: product.headerName,
                                  child: Text(
                                    toy.name,
                                    maxLines: 1,
                                    style: productNameStyle(look),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Moved(
                          node: product.headerPrice,
                          alignment: Alignment.centerRight,
                          selfFade: true,
                          child: FlightSpot(
                            tag: 'price ${toy.id}',
                            child: AsPicture(
                              node: product.headerPrice,
                              child: RollingPrice(
                                price,
                                style: productPriceStyle(look),
                                name: 'product price',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Moved(
                      node: product.headerSubtitle,
                      alignment: Alignment.centerLeft,
                      selfFade: true,
                      child: AsPicture(
                        node: product.headerSubtitle,
                        child: Text(
                          '${toy.category.label} · Ages ${toy.ages}',
                          style: lineStyle(look.dim),
                        ),
                      ),
                    ),
                  ],
                ),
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
class _Label extends StatefulWidget {
  /// The most room a chip takes.
  static const room = Size(220, 26);

  /// How far below a chip, with no lift, the middle of its pin is.
  static const below = 15.0;

  final String text;
  final ShopLook look;
  final GerakNode node;

  const _Label(this.text, {required this.look, required this.node});

  @override
  State<_Label> createState() => _LabelState();
}

class _LabelState extends State<_Label> {
  late final ValueNotifier<double> _lift = ValueNotifier(_liftOf(widget.node));

  static double _liftOf(GerakNode node) =>
      math.max(node.pose['lift'] ?? 0, 0.0);

  void _syncLift() {
    final next = _liftOf(widget.node);
    if ((next - _lift.value).abs() >= 0.05) {
      _lift.value = next;
    }
  }

  @override
  void initState() {
    super.initState();
    widget.node.addListener(_syncLift);
  }

  @override
  void didUpdateWidget(_Label oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.node, widget.node)) {
      oldWidget.node.removeListener(_syncLift);
      widget.node.addListener(_syncLift);
      _lift.value = _liftOf(widget.node);
    }
  }

  @override
  void dispose() {
    widget.node.removeListener(_syncLift);
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final fade = FadeScope.of(context);
    return CustomPaint(
      foregroundPainter: _Stem(
        lift: _lift,
        baseLength: _Label.below - 5,
        stem: fadeColour(look.card, fade),
        pin: fadeColour(look.accent, fade),
      ),
      child: RepaintBoundary(
        child: SizedBox(
          height: _Label.room.height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fadeColour(look.card, fade),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: fadeColour(look.line, fade)),
              boxShadow: [
                BoxShadow(
                  color: fadeColour(look.shadow, fade),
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
                  widget.text,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: fadeColour(look.ink, fade),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A label's stem, [baseLength] px plus any [lift] down from the middle of the bottom of its chip,
/// and its pin.
class _Stem extends CustomPainter {
  final ValueListenable<double> lift;
  final double baseLength;
  final Color stem;
  final Color pin;
  final Paint _linePaint;
  final Paint _stemPaint;
  final Paint _pinPaint;

  _Stem({
    required this.lift,
    required this.baseLength,
    required this.stem,
    required this.pin,
  }) : _linePaint = Paint()
         ..color = stem
         ..strokeWidth = 1.5,
       _stemPaint = Paint()..color = stem,
       _pinPaint = Paint()..color = pin,
       super(repaint: lift);

  @override
  void paint(Canvas canvas, Size size) {
    final top = Offset(size.width / 2, size.height);
    final end = top.translate(0, baseLength + lift.value);
    canvas
      ..drawLine(top, end, _linePaint)
      ..drawCircle(end.translate(0, 5), 5, _stemPaint)
      ..drawCircle(end.translate(0, 5), 3, _pinPaint);
  }

  @override
  bool shouldRepaint(_Stem old) =>
      !identical(old.lift, lift) ||
      old.baseLength != baseLength ||
      old.stem != stem ||
      old.pin != pin;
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
                    Text(feature.label, style: nameStyle(look.ink)),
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

/// The bar at the sheet's foot: the button that adds the toy to the sack, in the colour and size
/// chosen.
class _AddBar extends StatelessWidget {
  final String price;
  final ShopLook look;
  final double bottom;
  final VoidCallback onAdd;

  const _AddBar({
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
      // Off while a present flies into the sack: one toy goes in at a time.
      child: ValueListenableBuilder<Offset?>(
        valueListenable: context.read<ShopStage>().present.flight,
        builder: (context, flight, _) => _addButton(on: flight == null),
      ),
    ),
  );

  Widget _addButton({required bool on}) => Semantics(
    button: true,
    enabled: on,
    label: 'Add to sack, $price',
    excludeSemantics: true,
    child: GestureDetector(
      key: const ValueKey<String>('add to sack'),
      behavior: HitTestBehavior.opaque,
      onTap: on ? onAdd : null,
      child: SizedBox(
        height: 50,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: on ? 1 : 0.45),
          duration: const Duration(milliseconds: 160),
          builder: (context, strength, label) => DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(look.page, look.accent, strength),
              borderRadius: BorderRadius.circular(25),
            ),
            child: label,
          ),
          child: Center(
            child: Text(
              'Add to sack · $price',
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
  );
}
