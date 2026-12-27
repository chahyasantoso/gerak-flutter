import 'catalogue.dart';
import 'checkout.dart';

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

/// The open toy was tapped on its product page, to play it again.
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

/// The toy [id] at the front of the shelf was tapped, or its card: it plays, and its product page
/// opens.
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

/// "Undo" on the sack's page: the line taken out last goes back where it stood.
final class LineRestored extends ShopEvent {
  const LineRestored();
}

/// "Checkout" on the sack's page was tapped, on [today]: the checkout opens at its first step.
final class CheckoutOpened extends ShopEvent {
  final DateTime today;
  const CheckoutOpened(this.today);
}

/// Back on the checkout: to the step before, or from the first step to the sack's page.
final class CheckoutBack extends ShopEvent {
  const CheckoutBack();
}

/// The checkout was closed from whichever step it showed, as by a swipe that took its page away.
final class CheckoutClosed extends ShopEvent {
  const CheckoutClosed();
}

/// The checkout was asked to show [step]: by "Next", a swipe or the step bar. A step after one
/// with problems cannot be reached; that one shows instead, with its problems.
final class StepChosen extends ShopEvent {
  final CheckoutStep step;
  const StepChosen(this.step);
}

/// The text in the checkout's [field] changed to [value].
final class FieldChanged extends ShopEvent {
  final Field field;
  final String value;
  const FieldChanged(this.field, this.value);
}

/// [delivery] was chosen for the sack.
final class DeliveryChosen extends ShopEvent {
  final Delivery delivery;
  const DeliveryChosen(this.delivery);
}

/// Gift wrap was switched [on] or off.
final class GiftWrapChosen extends ShopEvent {
  final bool on;
  const GiftWrapChosen(this.on);
}

/// [payBy] was chosen to pay the order with.
final class PayByChosen extends ShopEvent {
  final PayBy payBy;
  const PayByChosen(this.payBy);
}

/// "Place order" was tapped. Paid by card it goes to be placed; with QRIS its code shows first.
final class OrderPlaced extends ShopEvent {
  const OrderPlaced();
}

/// The order's QRIS code was paid, as the pretend bank says: the order goes to be placed.
final class QrisPaid extends ShopEvent {
  const QrisPaid();
}

/// "Cancel" under the QRIS code, or back while it shows: the code goes, unpaid, and the review
/// shows again.
final class QrisCancelled extends ShopEvent {
  const QrisCancelled();
}

/// The order being placed went through.
final class OrderConfirmed extends ShopEvent {
  const OrderConfirmed();
}

/// "Back to the shop" on the order's page: the sack is on its way, so it empties, and every page
/// closes.
final class OrderFinished extends ShopEvent {
  const OrderFinished();
}
