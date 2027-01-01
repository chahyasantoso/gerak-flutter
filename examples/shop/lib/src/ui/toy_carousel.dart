import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/catalogue.dart';
import '../motion/shelf_layout.dart';
import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';
import 'open_toy.dart';
import 'parts/toy_card.dart';

/// The carousel's height, its cards' shadows included.
const carouselHeight = 160.0;

/// How much of the carousel's width each card takes; the next card peeks in at the side.
const cardShare = 0.84;

/// The toys the filter shows, as cards to swipe through without end in either direction. Its page
/// turns the shelf: the card in the middle is the toy at the front of the shelf. Tapping that card
/// opens its toy; tapping a card either side slides it to the middle.
class ToyCarousel extends StatefulWidget {
  const ToyCarousel({super.key});

  @override
  State<ToyCarousel> createState() => _ToyCarouselState();
}

class _ToyCarouselState extends State<ToyCarousel> {
  late final ShopStage _stage;
  late final PageController _carousel;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>();
    _carousel = PageController(
      viewportFraction: cardShare,
      initialPage: carouselBase + _stage.centrePage,
    );
    _stage.follow(_carousel);
  }

  @override
  void dispose() {
    _stage.unfollow(_carousel);
    _carousel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (:started, :filter, :picked) = context
        .select<
          ShopController,
          ({bool started, ToyCategory? filter, String? picked})
        >(
          (c) => (
            started: c.state.started,
            filter: c.state.filter,
            picked: c.state.picked,
          ),
        );
    final shown = toysIn(filter);
    final filterName = filter?.name ?? 'all';
    return SizedBox(
      height: carouselHeight,
      child: PageView.builder(
        key: const ValueKey<String>('toy carousel'),
        controller: _carousel,
        // One toy has nowhere to go.
        physics: shown.length > 1 ? null : const NeverScrollableScrollPhysics(),
        // No item count: the pages go on without end, each showing the list's toys in turn.
        itemBuilder: (context, index) {
          // None before the shop opens, under the loading page: they come in as it opens.
          if (!started) return const SizedBox.shrink();
          final page = index - carouselBase;
          final toy = shown[page % shown.length];
          return ToyTile(
            // A new filter makes new cards, which spring in.
            key: ValueKey('$filterName $page'),
            filter: filterName,
            toy: toy,
            page: page,
            picked: picked == toy.id,
          );
        },
      ),
    );
  }
}

/// One toy's card in the carousel, on its [page] (counted from [carouselBase]), shown at its
/// node's pose.
class ToyTile extends StatefulWidget {
  /// The filter the card was made for: a card made for another filter is another card.
  final String filter;
  final Toy toy;
  final int page;

  final bool picked;

  const ToyTile({
    super.key,
    required this.filter,
    required this.toy,
    required this.page,
    required this.picked,
  });

  @override
  State<ToyTile> createState() => _ToyTileState();
}

class _ToyTileState extends State<ToyTile> {
  late final ShopStage _stage;
  late final GerakNode _node;
  late final ({GerakNode name, GerakNode price}) _text;
  late final GerakNode _headline;

  String get _slot => '${widget.toy.id}/${widget.page}';

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>();
    _node = _stage.attachCard(_slot, filter: widget.filter);
    _text = _stage.cardText(_slot, filter: widget.filter);
    _headline = _stage.pageHeadline(_slot, filter: widget.filter);
  }

  @override
  void dispose() {
    _stage.detachCard(_slot, filter: widget.filter);
    super.dispose();
  }

  /// Opens the toy from the card in the middle, its name and price flying from here; a card either
  /// side slides to the middle first.
  void _tap() {
    if (_stage.isCentre(widget.page)) {
      openToy(context, widget.toy.id);
    } else {
      _stage.scrollToPage(widget.page);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 4, 6, 16),
    // It fades with the panel as a product page opens, inside its page's own layer. Headlines
    // only drift sideways (`headlineDrift` = 26 px) on side pages, so vertical bleed is zero.
    child: ValueListenableBuilder<int>(
      valueListenable: _stage.centre,
      builder: (context, centrePage, _) {
        final centre = widget.page == centrePage;
        final bleedInsets = centre
            ? EdgeInsets.zero
            : (widget.page < centrePage
                  ? const EdgeInsets.only(right: 28)
                  : const EdgeInsets.only(left: 28));
        return AsPicture(
          node: _stage.product.panel,
          bleedInsets: bleedInsets,
          child: Moved(
            node: _node,
            selfFade: true,
            child: Posed<double>(
              node: _node,
              pick: (_) => _node.opacity,
              builder: (context, opacity, child) => FadeScope(
                opacity: FadeScope.of(context) * opacity,
                child: child!,
              ),
              child: Semantics(
                button: true,
                label: widget.toy.name,
                child: GestureDetector(
                  key: ValueKey<String>('card $_slot'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _tap,
                  // Only the card in the middle has its name, price and dots ready to fly, so no two
                  // cards share a hero.
                  child: ToyCard(
                    toy: widget.toy,
                    picked: widget.picked,
                    headline: _headline,
                    size: context.select<ShopController, int>(
                      (shop) => shop.state.sizeOf(widget.toy.id),
                    ),
                    nameNode: centre ? _text.name : null,
                    priceNode: centre ? _text.price : null,
                    dotsFlight: centre ? _stage.product.dotsFlight : null,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
