import '../domain/scene_effect.dart';

/// Shows the machine's effects. The controller knows only this.
abstract interface class SceneMotion {
  void play(SceneEffect effect);
}
