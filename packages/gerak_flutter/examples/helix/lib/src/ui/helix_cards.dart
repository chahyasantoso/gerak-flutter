import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/helix_geometry.dart';
import '../motion/helix_card.dart';
import '../state/card_shape.dart';
import 'card_layer.dart';
import 'curved/curved_card_layer.dart';
import 'parts/card_face.dart';

/// The cards in the shape chosen: [CardLayer] for flat panels, [CurvedCardLayer] for cards bent
/// round the helix. Both take the same cards, builder and taps.
class HelixCards extends StatelessWidget {
  final List<HelixCard> cards;
  final void Function(int index)? onTap;

  const HelixCards({super.key, required this.cards, this.onTap});

  @override
  Widget build(BuildContext context) {
    final itemBuilder = context.read<HelixItemBuilder>();
    return switch (context.watch<CardShapeChoice>().shape) {
      CardShape.flat => CardLayer(
        cards: cards,
        itemBuilder: itemBuilder,
        onTap: onTap,
      ),
      CardShape.curved => CurvedCardLayer(
        cards: cards,
        itemBuilder: itemBuilder,
        onTap: onTap,
        cardSize: CardFace.size,
        radius: context.read<HelixGeometry>().radius,
        label: (index) => 'Item ${index + 1}',
      ),
    };
  }
}
