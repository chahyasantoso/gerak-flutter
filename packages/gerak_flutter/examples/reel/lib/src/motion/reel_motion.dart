import '../domain/reel_effect.dart';

/// Shows the machine's effects. The controller knows only this.
abstract interface class ReelMotion {
  void play(ReelEffect effect);
}
