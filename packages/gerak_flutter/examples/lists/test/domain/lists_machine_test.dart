import 'package:flutter_test/flutter_test.dart';
import 'package:lists/src/domain/list_item.dart';
import 'package:lists/src/domain/lists_effect.dart';
import 'package:lists/src/domain/lists_event.dart';
import 'package:lists/src/domain/lists_machine.dart';
import 'package:lists/src/domain/lists_state.dart';

void main() {
  final start = ListsState.initial(count: 4);

  List<int> ids(ListsState state) => [for (final item in state.items) item.id];

  test('starts in the animated section with items numbered from 1', () {
    expect(start.section, Section.animated);
    expect(ids(start), [1, 2, 3, 4]);
    expect(start.items.first, ListItem.numbered(1));
    expect(start.nextId, 5);
  });

  test('switches section, and showing the same one changes nothing', () {
    final step = transition(start, const ShowSection(Section.helix));
    expect(step.state.section, Section.helix);
    expect(step.effect, isA<SectionShown>());

    final same = transition(step.state, const ShowSection(Section.helix));
    expect(same.state, same.state);
    expect(identical(same.state, step.state), isTrue);
    expect(same.effect, isA<Unchanged>());
  });

  test('adds a new item at the top, moving every other one down', () {
    final step = transition(start, const AddItem());
    expect(ids(step.state), [5, 1, 2, 3, 4]);
    expect(step.state.nextId, 6);
    final effect = step.effect as ItemAdded;
    expect(effect.id, 5);
    expect(effect.index, 0);
    expect(effect.below, [1, 2, 3, 4]);
  });

  test('a delete throws the item out first, keeping it in the list', () {
    final step = transition(start, const RemoveItem(2));
    expect(ids(step.state), [1, 2, 3, 4]);
    expect(step.state.leaving, {2});
    expect(step.effect, isA<ItemLeaving>());
    expect((step.effect as ItemLeaving).id, 2);
  });

  test('a second delete of an item on its way out, or of an unknown one, changes nothing', () {
    final leaving = transition(start, const RemoveItem(2)).state;
    final again = transition(leaving, const RemoveItem(2));
    expect(identical(again.state, leaving), isTrue);
    expect(again.effect, isA<Unchanged>());

    final unknown = transition(start, const RemoveItem(99));
    expect(identical(unknown.state, start), isTrue);
  });

  test(
    'when the exit ends the item leaves, and the items after it move up',
    () {
      final leaving = transition(start, const RemoveItem(2)).state;
      final step = transition(leaving, const ItemGone(2));
      expect(ids(step.state), [1, 3, 4]);
      expect(step.state.leaving, isEmpty);
      final effect = step.effect as ItemRemoved;
      expect(effect.id, 2);
      expect(effect.index, 1);
      expect(effect.below, [3, 4]);
    },
  );

  test('an exit ending for an item already gone changes nothing', () {
    final step = transition(start, const ItemGone(99));
    expect(identical(step.state, start), isTrue);
    expect(step.effect, isA<Unchanged>());
  });

  test('new ids keep counting after a delete, so no two items share one', () {
    var state = transition(start, const RemoveItem(4)).state;
    state = transition(state, const ItemGone(4)).state;
    state = transition(state, const AddItem()).state;
    expect(ids(state), [5, 1, 2, 3]);
  });

  test(
    'a shuffle keeps the same items in a new order, the same for the same seed',
    () {
      final step = transition(start, const ShuffleItems(7));
      expect(ids(step.state), isNot([1, 2, 3, 4]));
      expect(ids(step.state).toSet(), {1, 2, 3, 4});
      expect((step.effect as ItemsReordered).ids, ids(step.state));
      expect(
        ids(transition(start, const ShuffleItems(7)).state),
        ids(step.state),
      );
    },
  );

  test('every seed gives a new order, and one item has nothing to shuffle', () {
    for (var seed = 0; seed < 50; seed++) {
      expect(
        ids(transition(start, ShuffleItems(seed)).state),
        isNot([1, 2, 3, 4]),
      );
    }
    final one = ListsState.initial(count: 1);
    final step = transition(one, const ShuffleItems(3));
    expect(identical(step.state, one), isTrue);
    expect(step.effect, isA<Unchanged>());
  });
}
