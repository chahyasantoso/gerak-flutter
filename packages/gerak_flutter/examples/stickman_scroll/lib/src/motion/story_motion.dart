import '../domain/story_effect.dart';

/// What the controller needs from the animation side: show each effect.
abstract interface class StoryMotion {
  void play(StoryEffect effect);
}
