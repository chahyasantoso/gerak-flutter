import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/helix_geometry.dart';

/// One card on stage: the item it shows, the node its widget reads, and its gerak element.
final class HelixCard {
  final int index;
  final GerakNode node;
  final GerakElement<Object> element;

  const HelixCard(this.index, this.node, this.element);
}

/// A card's place on the helix: which item it is and the helix's shape.
final class HelixSlot {
  final int index;
  final HelixGeometry geometry;

  const HelixSlot(this.index, this.geometry);
}

/// Puts a card on the helix by a spin it is driven by: `t` is the spin, in items.
final onHelix = Move<HelixSlot>(
  (t, start, slot, world) => slot.geometry.poseAt(slot.index - t),
  name: 'onHelix',
);
