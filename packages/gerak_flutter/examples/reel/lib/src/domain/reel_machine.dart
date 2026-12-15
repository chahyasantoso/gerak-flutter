import 'reel_effect.dart';
import 'reel_event.dart';
import 'reel_script.dart';
import 'reel_state.dart';

/// The next state and the effect to show, for [event] in [state]. Pure: no clock, no Flutter.
({ReelState state, ReelEffect effect}) transition(
  ReelState state,
  ReelEvent event,
) {
  switch (event) {
    case Started():
      // With reduced motion the reel starts on its last frame, everything in place and still.
      return state.reduced
          ? (
              state: state.copyWith(playing: false, finished: true),
              effect: const Seek(Script.lengthMs, play: false),
            )
          : (state: state.copyWith(playing: true), effect: const Play());
    case PlayToggled():
      if (state.playing) {
        return (state: state.copyWith(playing: false), effect: const Pause());
      }
      // At the end, a tap plays it again; the timeline plays from 0 when it is at its end.
      return (
        state: state.copyWith(playing: true, finished: false),
        effect: const Play(),
      );
    case Replayed():
      return (
        state: state.copyWith(playing: true, finished: false),
        effect: const Seek(0, play: true),
      );
    case TimeShown(:final ms, :final playing):
      final next = state.copyWith(
        playing: playing,
        finished: ms >= Script.lengthMs,
      );
      return (state: next == state ? state : next, effect: const Unchanged());
  }
}
