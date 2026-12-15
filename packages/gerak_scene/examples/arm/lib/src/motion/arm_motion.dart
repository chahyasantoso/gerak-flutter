import '../domain/arm_effect.dart';

/// What the controller needs from the motion: a way to get the scene ready, and to show effects.
abstract interface class ArmMotion {
  /// Loads the 3D engine and the arm model; completes when they can draw.
  Future<void> load();

  void play(ArmEffect effect);
}
