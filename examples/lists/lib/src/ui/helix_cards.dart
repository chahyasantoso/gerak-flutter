import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/helix_geometry.dart';
import '../motion/helix_stage.dart';
import '../state/card_shape.dart';
import 'curved/curved_card_layer.dart';

/// Builds the widget for one item, as a `ListView.builder` does; called only for cards that exist.
typedef HelixItemBuilder = Widget Function(BuildContext context, int index);

/// The helix's cards in the shape chosen: flat panels in one shared perspective, or bent round the
/// helix by [CurvedCardLayer]. Either way they paint in item order: each card draws over every card
/// before it, wherever the helix has turned them, as a list's items stack.
class HelixCards extends StatelessWidget {
  final List<HelixCard> cards;
  final HelixItemBuilder itemBuilder;
  final Size cardSize;
  final String Function(int index) label;

  const HelixCards({
    super.key,
    required this.cards,
    required this.itemBuilder,
    required this.cardSize,
    required this.label,
  });

  @override
  Widget build(BuildContext context) =>
      switch (context.watch<CardShapeChoice>().shape) {
        CardShape.flat => SizedBox.expand(
          child: Perspective(
            distance: 900,
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (final card in inItemOrder(cards))
                  Moved(
                    key: ObjectKey(card.node),
                    node: card.node,
                    child: itemBuilder(context, card.index),
                  ),
              ],
            ),
          ),
        ),
        CardShape.curved => CurvedCardLayer(
          cards: cards,
          itemBuilder: itemBuilder,
          cardSize: cardSize,
          radius: context.read<HelixGeometry>().radius,
          label: label,
        ),
      };
}

/// [cards] by item index, first to last, so later items paint on top.
List<HelixCard> inItemOrder(List<HelixCard> cards) =>
    [...cards]..sort((a, b) => a.index.compareTo(b.index));
