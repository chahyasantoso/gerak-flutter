import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/catalogue.dart';
import '../domain/checkout.dart';
import '../domain/qris.dart';
import '../domain/shop_effect.dart';
import '../domain/shop_event.dart';
import '../domain/shop_machine.dart';
import '../domain/shop_state.dart';
import '../motion/shop_motion.dart';

/// Holds the shop's state, steps the machine for each event, hands the effect to the
/// [ShopMotion] and tells listeners when the state changed. It knows nothing about gerak.
final class ShopController extends ChangeNotifier {
  final ShopMotion _motion;
  ShopState _state;
  bool _disposed = false;

  /// Today's date, for the card's expiry; the clock's when null.
  final DateTime Function() _today;

  /// Placing the order: it goes through when this ends.
  Timer? _placing;

  /// The pretend bank, while the order's QRIS code shows: it says the code is paid when this
  /// ends.
  Timer? _paying;

  ShopController({
    required this._motion,
    ShopState? initial,
    DateTime Function()? today,
  }) : _state = initial ?? const ShopState(),
       _today = today ?? DateTime.now;

  ShopState get state => _state;

  void start() => _dispatch(const Started());
  void choose(ToyCategory? filter) => _dispatch(FilterChosen(filter));
  void pick(String id) => _dispatch(ToyPicked(id));
  void tapTree() => _dispatch(const TreeTapped());
  void tapSnow(double angle, double distance) =>
      _dispatch(SnowTapped(angle, distance));
  void toggleLook() => _dispatch(const LookToggled());

  /// The phone's own light or dark setting changed to [night] (dark) or day (light).
  void phoneLook({required bool night}) => _dispatch(PhoneLookChanged(night));

  void openProduct(String id) => _dispatch(ProductOpened(id));
  void closeProduct() => _dispatch(const ProductClosed());
  void chooseColourway(int index) => _dispatch(ColourChosen(index));
  void chooseSize(int index) => _dispatch(SizeChosen(index));
  void showFeature(int index) => _dispatch(FeatureChosen(index));
  void addToBag() => _dispatch(const AddedToBag());
  void openSack() => _dispatch(const SackOpened());
  void closeSack() => _dispatch(const SackClosed());
  void chooseQuantity(String key, int quantity) =>
      _dispatch(QuantityChosen(key, quantity));
  void removeLine(String key) => _dispatch(LineRemoved(key));
  void restoreLine() => _dispatch(const LineRestored());
  void openCheckout() => _dispatch(CheckoutOpened(_today()));
  void checkoutBack() => _dispatch(const CheckoutBack());
  void closeCheckout() => _dispatch(const CheckoutClosed());
  void chooseStep(CheckoutStep step) => _dispatch(StepChosen(step));
  void fill(Field field, String value) => _dispatch(FieldChanged(field, value));
  void chooseDelivery(Delivery delivery) => _dispatch(DeliveryChosen(delivery));
  void giftWrap({required bool on}) => _dispatch(GiftWrapChosen(on));
  void payBy(PayBy payBy) => _dispatch(PayByChosen(payBy));
  void cancelQris() => _dispatch(const QrisCancelled());
  void finishOrder() => _dispatch(const OrderFinished());

  /// "Next" on the checkout: the step after the one it shows.
  void next() {
    final checkout = _state.checkout;
    if (checkout == null || checkout.step == CheckoutStep.review) return;
    chooseStep(CheckoutStep.values[checkout.step.index + 1]);
  }

  /// Places the order: by card it goes through after [placingMs], as if a shop were behind it.
  /// With QRIS its code shows first; the pretend bank says it is paid after [qrisPaidMs], and the
  /// order goes through [qrisPaidShowMs] after that.
  void placeOrder() {
    _dispatch(const OrderPlaced());
    final checkout = _state.checkout;
    if (checkout == null) return;
    if (checkout.scanning) {
      _paying?.cancel();
      _paying = Timer(const Duration(milliseconds: qrisPaidMs), () {
        _paying = null;
        _dispatch(const QrisPaid());
        _confirmAfter(qrisPaidShowMs);
      });
    } else if (checkout.placing) {
      _confirmAfter(placingMs);
    }
  }

  void _confirmAfter(int ms) {
    _placing?.cancel();
    _placing = Timer(
      Duration(milliseconds: ms),
      () => _dispatch(const OrderConfirmed()),
    );
  }

  void _dispatch(ShopEvent event) {
    if (_disposed) return;
    final step = transition(_state, event);
    final changed = !identical(step.state, _state);
    _state = step.state;
    // A QRIS code that went, unpaid, is not paid after all.
    if (!(_state.checkout?.scanning ?? false)) {
      _paying?.cancel();
      _paying = null;
    }
    if (step.effect is! Unchanged) _motion.play(step.effect);
    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _placing?.cancel();
    _paying?.cancel();
    super.dispose();
  }
}
