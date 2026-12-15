import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../motion/helix_card.dart';

/// Builds the widget for one item, as a `ListView.builder` does; called only for cards that exist.
typedef HelixItemBuilder = Widget Function(BuildContext context, int index);

/// The cards in one shared perspective, painted far to near.
class CardLayer extends StatelessWidget {
  final List<HelixCard> cards;
  final HelixItemBuilder itemBuilder;

  /// Called with a card's index when it is tapped; null for cards that take no taps.
  final void Function(int index)? onTap;

  const CardLayer({
    super.key,
    required this.cards,
    required this.itemBuilder,
    this.onTap,
  });

  @override
  // Fill the scene, so drags and taps land anywhere a card is drawn, not only inside one card's box.
  Widget build(BuildContext context) => SizedBox.expand(
    child: Perspective(
      distance: 900,
      child: DepthStack(
        children: [
          for (final card in cards)
            Moved(
              key: ObjectKey(card.node),
              node: card.node,
              child: GestureDetector(
                onTap: onTap == null ? null : () => onTap!(card.index),
                child: itemBuilder(context, card.index),
              ),
            ),
        ],
      ),
    ),
  );
}
