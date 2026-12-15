/// What can happen to the scene.
sealed class SceneEvent {
  const SceneEvent();
}

/// The page is up and the scene can start.
final class Started extends SceneEvent {
  const Started();
}

/// The frame was tapped: play if paused, pause if playing.
final class PlayToggled extends SceneEvent {
  const PlayToggled();
}

/// Play the cycle again from its start.
final class Restarted extends SceneEvent {
  const Restarted();
}

/// The timeline showed scene time [ms], [playing] or not; from playing, the scrubber or a seek.
final class TimeShown extends SceneEvent {
  final double ms;
  final bool playing;

  const TimeShown(this.ms, {required this.playing});
}
