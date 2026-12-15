/// What the user does to the helix.
sealed class HelixEvent {
  const HelixEvent();
}

/// A drag or a wheel turn by [items], positive toward later cards.
final class DragBy extends HelixEvent {
  final double items;
  const DragBy(this.items);
}

/// The drag ends, moving at [itemsPerSecond].
final class Release extends HelixEvent {
  final double itemsPerSecond;
  const Release(this.itemsPerSecond);
}

/// A card is tapped: bring card [index] to the front.
final class Focus extends HelixEvent {
  final int index;
  const Focus(this.index);
}

/// The previous or next button: move the front by [by] cards.
final class StepBy extends HelixEvent {
  final int by;
  const StepBy(this.by);
}

/// Start or end the tour.
final class ToggleTour extends HelixEvent {
  const ToggleTour();
}
