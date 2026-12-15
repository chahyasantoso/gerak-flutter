/// What can happen to the bumper.
sealed class BumperEvent {
  const BumperEvent();
}

/// The page is up and the bumper can start.
final class Started extends BumperEvent {
  const Started();
}

/// The frame was tapped: play if paused, pause if playing.
final class PlayToggled extends BumperEvent {
  const PlayToggled();
}

/// Play the cycle again from its start.
final class Restarted extends BumperEvent {
  const Restarted();
}

/// The timeline showed scene time [ms], [playing] or not; from playing, the scrubber or a seek.
final class TimeShown extends BumperEvent {
  final double ms;
  final bool playing;

  const TimeShown(this.ms, {required this.playing});
}
