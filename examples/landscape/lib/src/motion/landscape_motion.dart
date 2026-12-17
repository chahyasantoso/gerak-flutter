import '../domain/landscape_effect.dart';

/// What shows an effect; the stage in the app, a recorder in tests.
abstract interface class LandscapeMotion {
  void play(LandscapeEffect effect);
}
