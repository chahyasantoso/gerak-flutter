import 'cart.dart';
import 'catalogue.dart';
import 'checkout.dart';

/// Leaves a nullable field of [ShopState.copyWith] as it is.
const Object _keep = Object();

/// What the shop shows: the chosen filter, the toy picked last, the cart, whether the shop has
/// opened, whether motion is reduced, whether it shows its night (dark mode) or its snowy day
/// (light mode), the toy whose product page is open, with the colourway and size chosen for each
/// toy, whether the sack's page is open, and the checkout over it.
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

  /// The id of the toy whose product page is open; null on the shop front.
  final String? open;

  /// The colourway chosen for each toy, by id; a toy left out has its first.
  final Map<String, int> colourways;

  /// The size chosen for each toy, by id; a toy left out has its first.
  final Map<String, int> sizes;

  /// The open toy's feature shown last, as an index into its features; null for none.
  final int? feature;

  /// Whether the sack's page is open, over the shop front or over the open product page.
  final bool sack;

  /// The line taken out of the sack last and where it stood, which "Undo" puts back; null when
  /// there is none to put back.
  final ({CartLine line, int index})? takenOut;

  /// The checkout, open over the sack's page; null when it is closed.
  final Checkout? checkout;

  /// The checkout's form as it was left, so it opens again as it was.
  final CheckoutForm form;

  const ShopState({
    this.filter,
    this.picked,
    this.cart = const Cart(),
    this.started = false,
    this.reduced = false,
    this.night = true,
    this.open,
    this.colourways = const {},
    this.sizes = const {},
    this.feature,
    this.sack = false,
    this.takenOut,
    this.checkout,
    this.form = const CheckoutForm(),
  });

  /// The toys the filter shows, in shelf order.
  List<Toy> get shown => toysIn(filter);

  /// The colourway chosen for toy [id].
  int colourwayOf(String id) => colourways[id] ?? 0;

  /// The size chosen for toy [id].
  int sizeOf(String id) => sizes[id] ?? 0;

  ShopState copyWith({
    Object? filter = _keep,
    Object? picked = _keep,
    Cart? cart,
    bool? started,
    bool? reduced,
    bool? night,
    Object? open = _keep,
    Map<String, int>? colourways,
    Map<String, int>? sizes,
    Object? feature = _keep,
    bool? sack,
    Object? takenOut = _keep,
    Object? checkout = _keep,
    CheckoutForm? form,
  }) => ShopState(
    filter: identical(filter, _keep) ? this.filter : filter as ToyCategory?,
    picked: identical(picked, _keep) ? this.picked : picked as String?,
    cart: cart ?? this.cart,
    started: started ?? this.started,
    reduced: reduced ?? this.reduced,
    night: night ?? this.night,
    open: identical(open, _keep) ? this.open : open as String?,
    colourways: colourways ?? this.colourways,
    sizes: sizes ?? this.sizes,
    feature: identical(feature, _keep) ? this.feature : feature as int?,
    sack: sack ?? this.sack,
    takenOut: identical(takenOut, _keep)
        ? this.takenOut
        : takenOut as ({CartLine line, int index})?,
    checkout: identical(checkout, _keep)
        ? this.checkout
        : checkout as Checkout?,
    form: form ?? this.form,
  );

  @override
  bool operator ==(Object other) =>
      other is ShopState &&
      other.filter == filter &&
      other.picked == picked &&
      other.cart == cart &&
      other.started == started &&
      other.reduced == reduced &&
      other.night == night &&
      other.open == open &&
      _sameMap(other.colourways, colourways) &&
      _sameMap(other.sizes, sizes) &&
      other.feature == feature &&
      other.sack == sack &&
      other.takenOut == takenOut &&
      other.checkout == checkout &&
      other.form == form;

  @override
  int get hashCode => Object.hash(
    filter,
    picked,
    cart,
    started,
    reduced,
    night,
    open,
    Object.hashAllUnordered(colourways.entries.map((e) => (e.key, e.value))),
    Object.hashAllUnordered(sizes.entries.map((e) => (e.key, e.value))),
    feature,
    sack,
    takenOut,
    checkout,
    form,
  );

  @override
  String toString() =>
      'ShopState(filter: ${filter?.name}, picked: $picked, cart: ${cart.count}, '
      'started: $started, reduced: $reduced, night: $night, open: $open, '
      'colourways: $colourways, sizes: $sizes, feature: $feature, sack: $sack, '
      'checkout: $checkout)';
}

bool _sameMap(Map<String, int> a, Map<String, int> b) {
  if (a.length != b.length) return false;
  for (final MapEntry(:key, :value) in a.entries) {
    if (b[key] != value) return false;
  }
  return true;
}
