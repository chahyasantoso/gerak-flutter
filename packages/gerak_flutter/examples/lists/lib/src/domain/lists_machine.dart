import 'dart:math';

import 'list_item.dart';
import 'lists_effect.dart';
import 'lists_event.dart';
import 'lists_state.dart';

typedef ListsStep = ({ListsState state, ListsEffect effect});

/// The demo's state machine: the next state and what to show, for each event. Pure: no clock, no
/// widgets, no gerak. An event that changes nothing returns the same state and [Unchanged].
ListsStep transition(ListsState state, ListsEvent event) => switch (event) {
  ShowSection(:final section) when section != state.section => (
    state: state.copyWith(section: section),
    effect: SectionShown(section),
  ),
  AddItem() => _add(state),
  ShuffleItems(:final seed) when state.items.length > 1 => _shuffle(
    state,
    seed,
  ),
  RemoveItem(:final id)
      when state.indexOf(id) >= 0 && !state.leaving.contains(id) =>
    (
      state: state.copyWith(leaving: {...state.leaving, id}),
      effect: ItemLeaving(id),
    ),
  ItemGone(:final id) when state.indexOf(id) >= 0 => _drop(state, id),
  _ => (state: state, effect: const Unchanged()),
};

ListsStep _add(ListsState state) {
  final item = ListItem.numbered(state.nextId);
  return (
    state: state.copyWith(
      items: [item, ...state.items],
      nextId: state.nextId + 1,
    ),
    effect: ItemAdded(
      item.id,
      0,
      below: [for (final old in state.items) old.id],
    ),
  );
}

ListsStep _shuffle(ListsState state, int seed) {
  final items = [...state.items];
  final random = Random(seed);
  // A shuffle that lands on the same order would show nothing, so try a few seeds' worth.
  for (var tries = 0; tries < 8; tries++) {
    items.shuffle(random);
    if (!_sameOrder(items, state.items)) break;
  }
  if (_sameOrder(items, state.items)) {
    items.add(items.removeAt(0));
  }
  return (
    state: state.copyWith(items: items),
    effect: ItemsReordered([for (final item in items) item.id]),
  );
}

bool _sameOrder(List<ListItem> a, List<ListItem> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i].id != b[i].id) return false;
  }
  return true;
}

ListsStep _drop(ListsState state, int id) {
  final index = state.indexOf(id);
  return (
    state: state.copyWith(
      items: [...state.items]..removeAt(index),
      leaving: {...state.leaving}..remove(id),
    ),
    effect: ItemRemoved(id, index, below: state.idsAfter(index)),
  );
}
