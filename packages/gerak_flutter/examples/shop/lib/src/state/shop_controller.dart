import 'package:flutter/foundation.dart';

import '../domain/catalogue.dart';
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

  ShopController({required this._motion, ShopState? initial})
    : _state = initial ?? const ShopState();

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

  void _dispatch(ShopEvent event) {
    if (_disposed) return;
    final step = transition(_state, event);
    final changed = !identical(step.state, _state);
    _state = step.state;
    if (step.effect is! Unchanged) _motion.play(step.effect);
    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
