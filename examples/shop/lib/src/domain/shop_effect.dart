import 'catalogue.dart';
import 'checkout.dart';

/// What the motion should show for a step of the machine.
sealed class ShopEffect {
  const ShopEffect();
}

/// Nothing to show.
final class Unchanged extends ShopEffect {
  const Unchanged();
}

/// The shop opens: the sign comes in and the [shown] toys land on the shelf, or, with [reduced],
/// everything is simply there.
final class Opened extends ShopEffect {
  final List<Toy> shown;
  final bool reduced;
  const Opened(this.shown, {required this.reduced});
}

/// The filter changed from showing [was] to showing [shown]. [focus] is the picked toy when the
/// filter still shows it, for the list to keep in view; null to go back to the first toy.
final class Filtered extends ShopEffect {
  final List<Toy> shown;
  final List<Toy> was;
  final String? focus;
  const Filtered(this.shown, {required this.was, this.focus});
}

/// The toy [id] was picked: it plays its move on the shelf.
final class Picked extends ShopEffect {
  final String id;
  const Picked(this.id);
}

/// The tree was tapped: it shakes, its lights chase round, and the presents hop.
final class TreeShaken extends ShopEffect {
  const TreeShaken();
}

/// The digger digs the snow at [distance] from its slew axis, in the direction [angle], as
/// [SnowTapped] gives them.
final class Dug extends ShopEffect {
  final double angle;
  final double distance;
  const Dug(this.angle, this.distance);
}

/// The shop turned to its night look ([night]) or its snowy day. The old look melts off the screen
/// from the top, as snow melts off a window.
final class LookChanged extends ShopEffect {
  final bool night;
  const LookChanged({required this.night});
}

/// Toy [id]'s product page opens: the toy hops off the shelf onto the turntable in front, the shelf
/// sinks back and the product sheet rises. The page's route drives it; [colourway] and [size]
/// are the paint and the size the toy has.
final class ProductOpen extends ShopEffect {
  final String id;
  final int colourway;
  final int size;
  const ProductOpen(this.id, {required this.colourway, required this.size});
}

/// Toy [id]'s product page closes, and the toy goes back to its place on the shelf.
final class ProductClose extends ShopEffect {
  final String id;
  const ProductClose(this.id);
}

/// Toy [id]'s paint fades to [rgb] (0xRRGGBB).
final class Repainted extends ShopEffect {
  final String id;
  final int rgb;
  const Repainted(this.id, this.rgb);
}

/// Toy [id] was set to size [size]: on the turntable it grows a little for the larger one.
final class Resized extends ShopEffect {
  final String id;
  final int size;
  const Resized(this.id, this.size);
}

/// Toy [id] turns to show its feature [index], and that feature's label stands out.
final class FeatureShown extends ShopEffect {
  final String id;
  final int index;
  const FeatureShown(this.id, this.index);
}

/// Toy [id] went into the sack in a present of its colour [rgb] (0xRRGGBB); the sack now holds
/// [count] toys.
final class Bagged extends ShopEffect {
  final String id;
  final int rgb;
  final int count;
  const Bagged(this.id, {required this.rgb, required this.count});
}

/// The sack's page opens, over the shop front or, when [overProduct], over toy's product page.
final class SackOpen extends ShopEffect {
  final bool overProduct;
  const SackOpen({required this.overProduct});
}

/// The sack's page closes.
final class SackClose extends ShopEffect {
  const SackClose();
}

/// The sack's line [key] now holds [quantity]; the sack holds [count] toys for [subtotal] rupiah.
final class Recounted extends ShopEffect {
  final String key;
  final int quantity;
  final int count;
  final int subtotal;
  const Recounted(
    this.key, {
    required this.quantity,
    required this.count,
    required this.subtotal,
  });
}

/// The line [key] taken out last is back in the sack at [index]; the sack holds [count] toys for
/// [subtotal] rupiah.
final class Rebagged extends ShopEffect {
  final String key;
  final int index;
  final int count;
  final int subtotal;
  const Rebagged(
    this.key, {
    required this.index,
    required this.count,
    required this.subtotal,
  });
}

/// The sack's line [key], which stood at [index], was taken out; the sack holds [count] toys for
/// [subtotal] rupiah, and is empty when [count] is 0.
final class Unbagged extends ShopEffect {
  final String key;
  final int index;
  final int count;
  final int subtotal;
  const Unbagged(
    this.key, {
    required this.index,
    required this.count,
    required this.subtotal,
  });
}

/// The checkout opens over the sack's page; the order costs [total] rupiah.
final class CheckoutOpen extends ShopEffect {
  final int total;
  const CheckoutOpen({required this.total});
}

/// The checkout closes, back to the sack's page.
final class CheckoutClose extends ShopEffect {
  const CheckoutClose();
}

/// The checkout moves from step [from] to [step].
final class StepTo extends ShopEffect {
  final CheckoutStep step;
  final CheckoutStep from;
  const StepTo(this.step, {required this.from});
}

/// [fields] on [step] have problems: the checkout shows [step] (it was on [from]) and each of the
/// fields shakes.
final class Shaken extends ShopEffect {
  final CheckoutStep step;
  final CheckoutStep from;
  final List<Field> fields;
  const Shaken(this.step, {required this.from, required this.fields});
}

/// The order now costs [total] rupiah: the delivery or the gift wrap changed.
final class Retotalled extends ShopEffect {
  final int total;
  const Retotalled({required this.total});
}

/// [payBy] now pays the order: the highlight springs to it, and the step shows what it asks.
final class PayChosen extends ShopEffect {
  final PayBy payBy;
  const PayChosen(this.payBy);
}

/// The order's QRIS code comes up over the checkout, waiting to be paid.
final class QrisShown extends ShopEffect {
  const QrisShown();
}

/// The QRIS code was paid: it says so, and the order is being placed.
final class QrisPaidShown extends ShopEffect {
  const QrisPaidShown();
}

/// The QRIS code goes, unpaid.
final class QrisGone extends ShopEffect {
  const QrisGone();
}

/// The order is being placed.
final class Placing extends ShopEffect {
  const Placing();
}

/// The order went through as [number], for [count] toys and [total] rupiah: its page opens.
final class Placed extends ShopEffect {
  final String number;
  final int count;
  final int total;
  const Placed(this.number, {required this.count, required this.total});
}

/// Back to the shop after the order: the sack empties and every page closes, the product page
/// too when [overProduct].
final class OrderClose extends ShopEffect {
  final bool overProduct;
  const OrderClose({required this.overProduct});
}
