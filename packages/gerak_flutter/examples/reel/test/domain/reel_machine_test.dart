import 'package:flutter_test/flutter_test.dart';
import 'package:reel/src/domain/reel_effect.dart';
import 'package:reel/src/domain/reel_event.dart';
import 'package:reel/src/domain/reel_machine.dart';
import 'package:reel/src/domain/reel_script.dart';
import 'package:reel/src/domain/reel_state.dart';

void main() {
  test('starts playing', () {
    final step = transition(const ReelState(), const Started());
    expect(step.state.playing, isTrue);
    expect(step.effect, isA<Play>());
  });

  test('with reduced motion starts on the last frame, still', () {
    final step = transition(const ReelState(reduced: true), const Started());
    expect(step.state, const ReelState(finished: true, reduced: true));
    expect(step.effect, const Seek(Script.lengthMs, play: false));
  });

  test('a tap pauses, and another plays on', () {
    const playing = ReelState(playing: true);
    final paused = transition(playing, const PlayToggled());
    expect(paused.state.playing, isFalse);
    expect(paused.effect, isA<Pause>());
    final again = transition(paused.state, const PlayToggled());
    expect(again.state.playing, isTrue);
    expect(again.effect, isA<Play>());
  });

  test('reaching the end marks it finished, and a tap then plays it again', () {
    const playing = ReelState(playing: true);
    final end = transition(
      playing,
      const TimeShown(Script.lengthMs, playing: false),
    );
    expect(end.state, const ReelState(finished: true));
    final again = transition(end.state, const PlayToggled());
    expect(again.state, const ReelState(playing: true));
    expect(again.effect, isA<Play>());
  });

  test('replay goes back to the start and plays', () {
    final step = transition(const ReelState(finished: true), const Replayed());
    expect(step.state, const ReelState(playing: true));
    expect(step.effect, const Seek(0, play: true));
  });

  test('a time that changes nothing keeps the same state', () {
    const playing = ReelState(playing: true);
    final step = transition(playing, const TimeShown(500, playing: true));
    expect(identical(step.state, playing), isTrue);
    expect(step.effect, isA<Unchanged>());
  });

  test('dragging back from the end clears finished', () {
    final step = transition(
      const ReelState(finished: true),
      const TimeShown(1200, playing: false),
    );
    expect(step.state.finished, isFalse);
  });
}
