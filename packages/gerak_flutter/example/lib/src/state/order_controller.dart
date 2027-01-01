import 'package:flutter/foundation.dart';

import '../domain/order_state.dart';

/// Holds the current [OrderState] for the Order demo page.
class OrderController extends ChangeNotifier {
  OrderState _state;

  /// Creates an [OrderController], starting in [Packing] by default.
  OrderController([this._state = const Packing(3)]);

  /// The current order state.
  OrderState get state => _state;

  /// Advances to the next state using [now] in ms.
  void next(double now) {
    _state = nextOrderState(_state, now);
    notifyListeners();
  }

  /// Steps back to the previous state using [now] in ms.
  void back(double now) {
    final prev = previousOrderState(_state, now);
    if (prev == _state) return;
    _state = prev;
    notifyListeners();
  }
}
