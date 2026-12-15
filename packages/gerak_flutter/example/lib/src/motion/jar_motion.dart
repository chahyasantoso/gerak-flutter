import '../domain/jar_effect.dart';

/// Shows each change of the jar as motion. The controller depends on this, not on gerak.
abstract interface class JarMotion {
  void play(JarEffect effect);
}
