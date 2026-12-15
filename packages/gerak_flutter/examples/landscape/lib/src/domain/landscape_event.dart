/// What the user does on the scene, in the scene's own pixels.
sealed class LandscapeEvent {
  const LandscapeEvent();
}

/// The pointer moved, pressed or not.
final class PointerMoved extends LandscapeEvent {
  final double x, y;
  const PointerMoved(this.x, this.y);
}

/// The pointer went down: on the lake it starts a ring trail, above it a gust.
final class PointerPressed extends LandscapeEvent {
  final double x, y;
  const PointerPressed(this.x, this.y);
}

/// The pointer came up or left.
final class PointerReleased extends LandscapeEvent {
  const PointerReleased();
}
