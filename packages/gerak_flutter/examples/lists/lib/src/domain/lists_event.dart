import 'lists_state.dart';

/// What can happen to the demo, from the user or from the motion.
sealed class ListsEvent {
  const ListsEvent();
}

final class ShowSection extends ListsEvent {
  final Section section;

  const ShowSection(this.section);
}

/// A new item at the top.
final class AddItem extends ListsEvent {
  const AddItem();
}

/// The user asked for the items in a new order. [seed] picks the order, so the machine stays pure:
/// the same seed always gives the same order.
final class ShuffleItems extends ListsEvent {
  final int seed;

  const ShuffleItems(this.seed);
}

/// The user deleted item [id]; it is thrown out first.
final class RemoveItem extends ListsEvent {
  final int id;

  const RemoveItem(this.id);
}

/// Item [id]'s exit has ended, so it leaves the list. Sent by the motion side.
final class ItemGone extends ListsEvent {
  final int id;

  const ItemGone(this.id);
}
