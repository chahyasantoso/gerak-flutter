import 'scene_effect.dart';
import 'scene_event.dart';
import 'scene_script.dart';
import 'scene_state.dart';

/// The next state and the effect to show, for [event] in [state]. Pure: no clock, no Flutter.
({SceneState state, SceneEffect effect}) transition(
  SceneState state,
  SceneEvent event,
) {
  switch (event) {
    case Started():
      // With reduced motion the scene starts as one still frame: landed, waving, the ribbon drawn.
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
        state: state.copyWith(beat: Beat.walk, playing: true),
        effect: const Seek(0, play: true),
      );
    case TimeShown(:final ms, :final playing):
      final beat = beatAt(ms);
      // Playing from the curtain back into the walk is the timeline looping round.
      final looped = playing && state.beat == Beat.curtain && beat == Beat.walk;
      final next = state.copyWith(
        beat: beat,
        playing: playing,
        loops: state.loops + (looped ? 1 : 0),
      );
      return (state: next == state ? state : next, effect: const Unchanged());
  }
}
