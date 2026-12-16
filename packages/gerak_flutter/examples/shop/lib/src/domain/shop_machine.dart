import 'cart.dart';
import 'catalogue.dart';
import 'shop_effect.dart';
import 'shop_event.dart';
import 'shop_state.dart';

/// The next state and the effect to show, for [event] in [state]. Pure: no clock, no Flutter.
({ShopState state, ShopEffect effect}) transition(
  ShopState state,
  ShopEvent event,
) {
  switch (event) {
    case Started():
      if (state.started) return (state: state, effect: const Unchanged());
      return (
        state: state.copyWith(started: true),
        effect: Opened(state.shown, reduced: state.reduced),
      );
    case FilterChosen(:final filter):
      if (filter == state.filter) {
        return (state: state, effect: const Unchanged());
      }
      final shown = toysIn(filter);
      // A picked toy the new filter hides is no longer picked.
      final keepsPick = shown.any((toy) => toy.id == state.picked);
      return (
        state: state.copyWith(
          filter: filter,
          picked: keepsPick ? state.picked : null,
        ),
        effect: Filtered(
          shown,
          was: state.shown,
          focus: keepsPick ? state.picked : null,
        ),
      );
    case ToyPicked(:final id):
      // Only a toy the filter shows can be picked: the others are down in the shelf.
      if (!state.shown.any((toy) => toy.id == id)) {
        return (state: state, effect: const Unchanged());
      }
      // Picking the same toy again plays it again.
      return (
        state: state.picked == id ? state : state.copyWith(picked: id),
        effect: Picked(id),
      );
    case TreeTapped():
      if (!state.started) return (state: state, effect: const Unchanged());
      return (state: state, effect: const TreeShaken());
    case SnowTapped(:final angle, :final distance):
      // Only a digger on the shelf can dig.
      if (!state.started || !state.shown.any((toy) => toy.id == 'digger')) {
        return (state: state, effect: const Unchanged());
      }
      return (state: state, effect: Dug(angle, distance));
    case LookToggled():
      return (
        state: state.copyWith(night: !state.night),
        effect: LookChanged(night: !state.night),
      );
    case PhoneLookChanged(:final night):
      if (night == state.night) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(night: night),
        effect: LookChanged(night: night),
      );
    case ProductOpened(:final id):
      // One page at a time, for a toy the shelf shows.
      if (!state.started ||
          state.open != null ||
          !state.shown.any((toy) => toy.id == id)) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(open: id, feature: null),
        effect: ProductOpen(
          id,
          colourway: state.colourwayOf(id),
          size: state.sizeOf(id),
        ),
      );
    case ProductClosed():
      final id = state.open;
      if (id == null) return (state: state, effect: const Unchanged());
      return (
        state: state.copyWith(open: null, feature: null),
        effect: ProductClose(id),
      );
    case ColourChosen(:final index):
      final toy = _openToy(state);
      if (toy == null ||
          index < 0 ||
          index >= toy.colourways.length ||
          index == state.colourwayOf(toy.id)) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(colourways: {...state.colourways, toy.id: index}),
        effect: Repainted(toy.id, toy.colourways[index].rgb),
      );
    case SizeChosen(:final index):
      final toy = _openToy(state);
      if (toy == null ||
          index < 0 ||
          index >= toy.sizes.length ||
          index == state.sizeOf(toy.id)) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(sizes: {...state.sizes, toy.id: index}),
        effect: Resized(toy.id, index),
      );
    case FeatureChosen(:final index):
      final toy = _openToy(state);
      if (toy == null || index < 0 || index >= toy.features.length) {
        return (state: state, effect: const Unchanged());
      }
      // The same feature again turns the toy to it again.
      return (
        state: state.feature == index ? state : state.copyWith(feature: index),
        effect: FeatureShown(toy.id, index),
      );
    case AddedToBag():
      final toy = _openToy(state);
      if (toy == null) return (state: state, effect: const Unchanged());
      final line = CartLine(
        toyId: toy.id,
        colourway: state.colourwayOf(toy.id),
        size: state.sizeOf(toy.id),
      );
      final cart = state.cart.add(line);
      // A line already at its most stays as it is.
      if (cart == state.cart) return (state: state, effect: const Unchanged());
      return (
        state: state.copyWith(cart: cart),
        effect: Bagged(toy.id, count: cart.count),
      );
  }
}

/// The toy whose product page is open, or null.
Toy? _openToy(ShopState state) {
  final id = state.open;
  return id == null ? null : toyById(id);
}
