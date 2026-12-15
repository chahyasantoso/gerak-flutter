import 'package:flutter_test/flutter_test.dart';
import 'package:stickman_scene/src/domain/scene_effect.dart';
import 'package:stickman_scene/src/domain/scene_event.dart';
import 'package:stickman_scene/src/domain/scene_machine.dart';
import 'package:stickman_scene/src/domain/scene_script.dart';
import 'package:stickman_scene/src/domain/scene_state.dart';

void main() {
  group('beatAt', () {
    test('splits the cycle into its six beats, in order', () {
      expect(beatAt(0), Beat.walk);
      expect(beatAt(Script.crouchMs - 1), Beat.walk);
      expect(beatAt(Script.crouchMs), Beat.crouch);
      expect(beatAt(Script.leapMs), Beat.leap);
      expect(beatAt(Script.wipeMs), Beat.leap);
      expect(beatAt(Script.landMs), Beat.land);
      expect(beatAt(Script.waveMs), Beat.wave);
      expect(beatAt(Script.stillMs), Beat.wave);
      expect(beatAt(Script.curtainMs), Beat.curtain);
      expect(beatAt(Script.cycleMs), Beat.curtain);
    });

    test('the curtain covers the frame before the reset, and the reveal ends with the cycle', () {
      // The curtain sweeps for 760 ms; the parts reset only once it covers everything.
      expect(Script.curtainMs + 760, lessThanOrEqualTo(Script.coveredMs));
      expect(Script.coveredMs, lessThan(Script.revealMs));
      expect(Script.revealMs, lessThan(Script.cycleMs));
      // The still frame comes after the ribbon is drawn and the comet gone, before the curtain.
      expect(Script.traceMs + 1450, lessThan(Script.stillMs));
      expect(Script.traceMs + 1350 + 220, lessThan(Script.stillMs));
      expect(Script.stillMs, lessThan(Script.curtainMs));
    });
  });

  group('transition', () {
    test('starting plays', () {
      final step = transition(const SceneState(), const Started());
      expect(step.state.playing, isTrue);
      expect(step.effect, isA<Play>());
    });

    test('starting with reduced motion shows one still frame', () {
      final step = transition(const SceneState(reduced: true), const Started());
      expect(step.state.playing, isFalse);
      expect(step.state.beat, Beat.wave);
      expect(step.effect, const Seek(Script.stillMs, play: false));
    });

    test('a toggle pauses when playing and plays when paused', () {
      final paused = transition(
        const SceneState(playing: true),
        const PlayToggled(),
      );
      expect(paused.state.playing, isFalse);
      expect(paused.effect, isA<Pause>());
      final playing = transition(paused.state, const PlayToggled());
      expect(playing.state.playing, isTrue);
      expect(playing.effect, isA<Play>());
    });

    test('a restart plays from the start', () {
      final step = transition(
        const SceneState(beat: Beat.wave),
        const Restarted(),
      );
      expect(step.state.beat, Beat.walk);
      expect(step.state.playing, isTrue);
      expect(step.effect, const Seek(0, play: true));
    });

    test(
      'a time shown moves the beat and keeps the state when nothing changed',
      () {
        const state = SceneState(playing: true);
        final quiet = transition(state, const TimeShown(100, playing: true));
        expect(quiet.state, same(state));
        final leap = transition(state, const TimeShown(2000, playing: true));
        expect(leap.state.beat, Beat.leap);
        expect(leap.effect, isA<Unchanged>());
      },
    );

    test('playing from the curtain into the walk counts a loop', () {
      const state = SceneState(beat: Beat.curtain, playing: true);
      final step = transition(state, const TimeShown(16, playing: true));
      expect(step.state.loops, 1);
      expect(step.state.beat, Beat.walk);
    });

    test('dragging back to the walk while paused is no loop', () {
      const state = SceneState(beat: Beat.curtain);
      final step = transition(state, const TimeShown(16, playing: false));
      expect(step.state.loops, 0);
    });
  });
}
