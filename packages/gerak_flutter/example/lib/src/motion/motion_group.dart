import '../domain/jar_effect.dart';
import 'jar_motion.dart';

/// Plays each effect on every part, in order, so new motion joins without changing the others.
final class MotionGroup implements JarMotion {
  final List<JarMotion> parts;

  const MotionGroup(this.parts);

  @override
  void play(JarEffect effect) {
    for (final part in parts) {
      part.play(effect);
    }
  }
}
