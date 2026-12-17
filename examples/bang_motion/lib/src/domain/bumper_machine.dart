import 'bumper_effect.dart';
import 'bumper_event.dart';
import 'bumper_script.dart';
import 'bumper_state.dart';

/// The next state and the effect to show, for [event] in [state]. Pure: no clock, no Flutter.
({BumperState state, BumperEffect effect}) transition(
  BumperState state,
  BumperEvent event,
) {
  switch (event) {
    case Started():
      // With reduced motion the bumper starts as one still frame, everything in place.
      return state.reduced
          ? (
              state: state.copyWith(
                beat: beatAt(Script.stillMs),
                playing: false,
              ),
              effect: const Seek(Script.stillMs, play: false),
            )
          : (state: state.copyWith(playing: true), effect: const Play());
    case PlayToggled():
      return state.playing
          ? (state: state.copyWith(playing: false), effect: const Pause())
          : (state: state.copyWith(playing: true), effect: const Play());
    case Restarted():
      return (
        state: state.copyWith(beat: Beat.title, playing: true),
        effect: const Seek(0, play: true),
      );
    case TimeShown(:final ms, :final playing):
      final beat = beatAt(ms);
      // Playing from the exit back into the title is the timeline looping round.
      final looped = playing && state.beat == Beat.exit && beat == Beat.title;
      final next = state.copyWith(
        beat: beat,
        playing: playing,
        loops: state.loops + (looped ? 1 : 0),
      );
      return (state: next == state ? state : next, effect: const Unchanged());
  }
}
