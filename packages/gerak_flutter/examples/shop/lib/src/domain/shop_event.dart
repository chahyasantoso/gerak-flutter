import 'catalogue.dart';

/// Something that happened in the shop: the user's taps, or the shop opening.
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
