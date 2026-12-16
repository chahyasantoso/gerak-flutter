import 'cart.dart';
import 'catalogue.dart';

/// Leaves a nullable field of [ShopState.copyWith] as it is.
const Object _keep = Object();

/// What the shop shows: the chosen filter, the toy picked last, the cart, whether the shop has
/// opened, whether motion is reduced, and whether it shows its night (dark mode) or its snowy day
/// (light mode).
final class ShopState {
  /// The category the chips filter by; null for All.
  final ToyCategory? filter;

  /// The id of the toy picked last, from the shelf or the list; null when none is.
  final String? picked;
  final Cart cart;
  final bool started;
  final bool reduced;

  /// True for the night look (dark mode), false for the snowy day (light mode).
  final bool night;

  const ShopState({
    this.filter,
    this.picked,
    this.cart = const Cart(),
    this.started = false,
    this.reduced = false,
    this.night = true,
  });

  /// The toys the filter shows, in shelf order.
  List<Toy> get shown => toysIn(filter);

  ShopState copyWith({
    Object? filter = _keep,
    Object? picked = _keep,
    Cart? cart,
    bool? started,
    bool? reduced,
    bool? night,
  }) => ShopState(
    filter: identical(filter, _keep) ? this.filter : filter as ToyCategory?,
    picked: identical(picked, _keep) ? this.picked : picked as String?,
    cart: cart ?? this.cart,
    started: started ?? this.started,
    reduced: reduced ?? this.reduced,
    night: night ?? this.night,
  );

  @override
  bool operator ==(Object other) =>
      other is ShopState &&
      other.filter == filter &&
      other.picked == picked &&
      other.cart == cart &&
      other.started == started &&
      other.reduced == reduced &&
      other.night == night;

  @override
  int get hashCode =>
      Object.hash(filter, picked, cart, started, reduced, night);

  @override
  String toString() =>
      'ShopState(filter: ${filter?.name}, picked: $picked, cart: ${cart.count}, '
      'started: $started, reduced: $reduced, night: $night)';
}
