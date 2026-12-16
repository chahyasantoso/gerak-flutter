import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/catalogue.dart';
import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';
import 'parts/toy_card.dart';

/// The carousel's height, its cards' shadows included.
const carouselHeight = 188.0;

/// How much of the carousel's width each card takes; the next card peeks in at the side.
const cardShare = 0.84;

/// The toys the filter shows, as cards to swipe through. Its scroll turns the shelf: the card in
/// the middle is the toy at the front of the shelf.
class ToyCarousel extends StatefulWidget {
  const ToyCarousel({super.key});

  @override
  State<ToyCarousel> createState() => _ToyCarouselState();
}

class _ToyCarouselState extends State<ToyCarousel> {
  final _carousel = PageController(viewportFraction: cardShare);
  late final ShopStage _stage;
  late final ScrollValue _scroll;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>();
    _scroll = _stage.follow(_carousel);
  }

  @override
  void dispose() {
    _stage.unfollow(_scroll);
    _carousel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ShopController>().state;
    final shown = state.shown;
    return SizedBox(
      height: carouselHeight,
      child: ScrollValueRefresh(
        scroll: [_scroll],
        child: PageView.builder(
          key: const ValueKey<String>('toy carousel'),
          controller: _carousel,
          itemCount: shown.length,
          // Keeps each card's State, and so its node, with its toy when the filter changes.
          findChildIndexCallback: (key) {
            final index = shown.indexWhere((toy) => ValueKey(toy.id) == key);
            return index < 0 ? null : index;
          },
          itemBuilder: (context, index) {
            final toy = shown[index];
            return ToyTile(
              key: ValueKey(toy.id),
              toy: toy,
              picked: state.picked == toy.id,
            );
          },
        ),
      ),
    );
  }
}

/// One toy's card in the carousel, shown at its node's pose.
class ToyTile extends StatefulWidget {
  final Toy toy;
  final bool picked;

  const ToyTile({super.key, required this.toy, required this.picked});

  @override
  State<ToyTile> createState() => _ToyTileState();
}

class _ToyTileState extends State<ToyTile> {
  late final ShopStage _stage;
  late final GerakNode _node;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>();
    _node = _stage.attachCard(widget.toy.id);
  }

  @override
  void dispose() {
    _stage.detachCard(widget.toy.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 4, 6, 16),
    child: Moved(
      node: _node,
      child: Semantics(
        button: true,
        label: widget.toy.name,
        child: GestureDetector(
          key: ValueKey<String>('card ${widget.toy.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => context.read<ShopController>().pick(widget.toy.id),
          child: ToyCard(toy: widget.toy, picked: widget.picked),
        ),
      ),
    ),
  );
}
