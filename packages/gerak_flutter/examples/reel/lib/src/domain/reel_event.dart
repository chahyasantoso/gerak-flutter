/// What can happen to the reel.
sealed class ReelEvent {
  const ReelEvent();
}

/// The page is up and the reel can start.
final class Started extends ReelEvent {
  const Started();
}

/// The frame was tapped: play if paused, pause if playing, and from the start once finished.
final class PlayToggled extends ReelEvent {
  const PlayToggled();
}

/// Play the piece again from its start.
final class Replayed extends ReelEvent {
  const Replayed();
}

/// The timeline showed scene time [ms], [playing] or not; from playing, the scrubber or a seek.
final class TimeShown extends ReelEvent {
  final double ms;
  final bool playing;

  const TimeShown(this.ms, {required this.playing});
}
