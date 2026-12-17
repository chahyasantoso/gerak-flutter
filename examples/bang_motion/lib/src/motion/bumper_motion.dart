import '../domain/bumper_effect.dart';

/// Shows the machine's effects. The controller knows only this.
abstract interface class BumperMotion {
  void play(BumperEffect effect);
}
