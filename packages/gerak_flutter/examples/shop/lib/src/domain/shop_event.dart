import 'catalogue.dart';

/// Something that happened in the shop: the user's taps, the shop opening, or the phone's own
/// light or dark setting changing.
sealed class ShopEvent {
  const ShopEvent();
}

/// The shop opened.
final class Started extends ShopEvent {
  const Started();
}

/// A chip was tapped: [filter] is its category, or null for All.
final class FilterChosen extends ShopEvent {
  final ToyCategory? filter;
  const FilterChosen(this.filter);
}

/// A toy was tapped, on the shelf or in the list.
final class ToyPicked extends ShopEvent {
  final String id;
  const ToyPicked(this.id);
}

/// The Christmas tree on the shelf was tapped.
final class TreeTapped extends ShopEvent {
  const TreeTapped();
}

/// The snow on the floor beside the digger was tapped, at [distance] from the digger's slew axis
/// in the direction [angle] (degrees: 0 along its arm at rest, -90 towards its front).
final class SnowTapped extends ShopEvent {
  final double angle;
  final double distance;
  const SnowTapped(this.angle, this.distance);
}

/// The sun or moon button in the top bar was tapped: the shop turns from night to day or back.
final class LookToggled extends ShopEvent {
  const LookToggled();
}

/// The phone's own setting changed while the shop was open: [night] is true for dark.
final class PhoneLookChanged extends ShopEvent {
  final bool night;
  const PhoneLookChanged(this.night);
}

/// "Look closer" on the card of toy [id] was tapped: its product page opens.
final class ProductOpened extends ShopEvent {
  final String id;
  const ProductOpened(this.id);
}

/// The product page was closed: its back button, a swipe from the screen's left edge, or the
/// phone's back.
final class ProductClosed extends ShopEvent {
  const ProductClosed();
}

/// Colourway [index] of the open toy was chosen.
final class ColourChosen extends ShopEvent {
  final int index;
  const ColourChosen(this.index);
}

/// Size [index] of the open toy was chosen.
final class SizeChosen extends ShopEvent {
  final int index;
  const SizeChosen(this.index);
}

/// Feature [index] of the open toy was tapped, to see where on the toy it is.
final class FeatureChosen extends ShopEvent {
  final int index;
  const FeatureChosen(this.index);
}

/// "Add to bag" on the product page was tapped.
final class AddedToBag extends ShopEvent {
  const AddedToBag();
}

/// The gift sack was tapped, on the shop front or on a product page, to open the sack's page.
final class SackOpened extends ShopEvent {
  const SackOpened();
}

/// The sack's page was closed: its back button, "Find a toy", a swipe or the phone's back.
final class SackClosed extends ShopEvent {
  const SackClosed();
}

/// The stepper of the sack's line [key] was set to [quantity]; 0 takes the line out.
final class QuantityChosen extends ShopEvent {
  final String key;
  final int quantity;
  const QuantityChosen(this.key, this.quantity);
}

/// The sack's line [key] was taken out.
final class LineRemoved extends ShopEvent {
  final String key;
  const LineRemoved(this.key);
}
