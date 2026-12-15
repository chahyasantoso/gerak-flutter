import '../domain/lists_effect.dart';
import '../domain/lists_event.dart';

/// Sends an event back to the state machine, as when an exit has ended.
typedef SendEvent = void Function(ListsEvent event);

/// What the controller needs from the animation side: show each effect, and send back what only
/// the motion knows, such as an exit ending.
abstract interface class ListsMotion {
  void play(ListsEffect effect, SendEvent send);
}

/// Plays each effect on every part, in order, so a new kind of motion joins without changing the
/// others.
final class MotionGroup implements ListsMotion {
  final List<ListsMotion> parts;

  const MotionGroup(this.parts);

  @override
  void play(ListsEffect effect, SendEvent send) {
    for (final part in parts) {
      part.play(effect, send);
    }
  }
}
