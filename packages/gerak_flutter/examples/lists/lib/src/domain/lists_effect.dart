import 'lists_state.dart';

/// What the motion side should show after a step of the machine.
sealed class ListsEffect {
  const ListsEffect();
}

final class Unchanged extends ListsEffect {
  const Unchanged();
}

final class SectionShown extends ListsEffect {
  final Section section;

  const SectionShown(this.section);
}

/// Item [id] went in at [index]; the items in [below] moved down one place to make room.
final class ItemAdded extends ListsEffect {
  final int id;
  final int index;
  final List<int> below;

  const ItemAdded(this.id, this.index, {this.below = const []});
}

/// Item [id] is on its way out.
final class ItemLeaving extends ListsEffect {
  final int id;

  const ItemLeaving(this.id);
}

/// Item [id] left the list from [index]; the items in [below] moved up one place into its gap.
final class ItemRemoved extends ListsEffect {
  final int id;
  final int index;
  final List<int> below;

  const ItemRemoved(this.id, this.index, {this.below = const []});
}

/// The items are in a new order, [ids], with the same items as before.
final class ItemsReordered extends ListsEffect {
  final List<int> ids;

  const ItemsReordered(this.ids);
}
