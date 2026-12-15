import '../domain/blocks_effect.dart';

/// What the controller needs from the motion: a way to get the scene ready, and to show effects.
abstract interface class BlocksMotion {
  /// Loads the 3D engine and builds the blocks; completes when they can draw.
  Future<void> load();

  void play(BlocksEffect effect);
}
