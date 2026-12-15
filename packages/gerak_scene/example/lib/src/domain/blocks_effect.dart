import 'layout.dart';

/// What the motion should show after an event.
sealed class BlocksEffect {
  const BlocksEffect();
}

/// Nothing changed.
final class Unchanged extends BlocksEffect {
  const Unchanged();
}

/// The blocks fall in, one after another, to their slots in [layout].
final class Enter extends BlocksEffect {
  final Layout layout;
  const Enter(this.layout);
}

/// The blocks spring to their slots in [layout], keeping [picked] lifted.
final class Rearrange extends BlocksEffect {
  final Layout layout;
  final int? picked;
  const Rearrange(this.layout, {this.picked});
}

/// Block [picked] rises in [layout] and [dropped], if any, goes back to its slot.
final class Pick extends BlocksEffect {
  final Layout layout;
  final int? picked;
  final int? dropped;
  const Pick(this.layout, {this.picked, this.dropped});
}
