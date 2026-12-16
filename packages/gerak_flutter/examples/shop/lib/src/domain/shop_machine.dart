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
  }
}
