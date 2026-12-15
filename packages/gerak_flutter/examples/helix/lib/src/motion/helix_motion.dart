import '../domain/helix_effect.dart';

/// What the controller needs from the animation side: show each effect. Nothing else.
abstract interface class HelixMotion {
  void play(HelixEffect effect);
}

/// Plays each effect on every part, in order, so a new kind of motion joins without changing the
/// others.
final class MotionGroup implements HelixMotion {
  final List<HelixMotion> parts;

  const MotionGroup(this.parts);

  @override
  void play(HelixEffect effect) {
    for (final part in parts) {
      part.play(effect);
    }
  }
}
