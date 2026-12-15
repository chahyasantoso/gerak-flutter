import 'layout.dart';

/// What happens to the demo.
sealed class BlocksEvent {
  const BlocksEvent();
}

/// The 3D engine is ready to draw.
final class Loaded extends BlocksEvent {
  const Loaded();
}

/// A layout button is pressed.
final class Arrange extends BlocksEvent {
  final Layout layout;
  const Arrange(this.layout);
}

/// The next button is pressed: lift the next block, after the one lifted now.
final class PickNext extends BlocksEvent {
  const PickNext();
}

/// The picked block goes back down.
final class Drop extends BlocksEvent {
  const Drop();
}
