import 'package:bang_motion/src/domain/bumper_effect.dart';
import 'package:bang_motion/src/domain/bumper_event.dart';
import 'package:bang_motion/src/domain/bumper_machine.dart';
import 'package:bang_motion/src/domain/bumper_script.dart';
import 'package:bang_motion/src/domain/bumper_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('beatAt', () {
    test('splits the cycle into title, accents and exit', () {
      expect(beatAt(0), Beat.title);
      expect(beatAt(Script.accentsMs - 1), Beat.title);
      expect(beatAt(Script.accentsMs), Beat.accents);
      expect(beatAt(Script.stillMs), Beat.accents);
      expect(beatAt(Script.exitMs), Beat.exit);
      expect(beatAt(Script.cycleMs), Beat.exit);
    });

    test(
      'everything lands before the still frame and leaves before the loop',
      () {
        expect(
          Script.letterAt(Script.letters.length - 1) + 540,
          lessThan(Script.stillMs),
        );
        expect(
          Script.pillAt(Script.tags.length - 1) + 440,
          lessThan(Script.stillMs),
        );
        // The last exit, the scene's, ends before the loop.
        expect(Script.exitMs + 180 + 460, lessThan(Script.cycleMs));
      },
    );
  });

  group('transition', () {
    test('starting plays', () {
      final step = transition(const BumperState(), const Started());
      expect(step.state.playing, isTrue);
      expect(step.effect, isA<Play>());
    });

    test('starting with reduced motion shows one still frame', () {
      final step = transition(
        const BumperState(reduced: true),
        const Started(),
      );
      expect(step.state.playing, isFalse);
      expect(step.state.beat, Beat.accents);
      expect(step.effect, const Seek(Script.stillMs, play: false));
    });

    test('a toggle pauses when playing and plays when paused', () {
      final paused = transition(
        const BumperState(playing: true),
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
        const BumperState(beat: Beat.exit),
        const Restarted(),
      );
      expect(step.state.beat, Beat.title);
      expect(step.state.playing, isTrue);
      expect(step.effect, const Seek(0, play: true));
    });

    test(
      'a time shown moves the beat and keeps the state when nothing changed',
      () {
        const state = BumperState(playing: true);
        final quiet = transition(state, const TimeShown(100, playing: true));
        expect(quiet.state, same(state));
        expect(quiet.effect, isA<Unchanged>());
        final accents = transition(state, const TimeShown(1500, playing: true));
        expect(accents.state.beat, Beat.accents);
        expect(accents.effect, isA<Unchanged>());
      },
    );

    test('playing from the exit into the title counts a loop', () {
      const state = BumperState(beat: Beat.exit, playing: true);
      final step = transition(state, const TimeShown(16, playing: true));
      expect(step.state.loops, 1);
      expect(step.state.beat, Beat.title);
    });

    test('dragging back to the title while paused is no loop', () {
      const state = BumperState(beat: Beat.exit);
      final step = transition(state, const TimeShown(16, playing: false));
      expect(step.state.loops, 0);
    });

    test('a pause from the scrubber shows in the state', () {
      const state = BumperState(playing: true);
      final step = transition(state, const TimeShown(100, playing: false));
      expect(step.state.playing, isFalse);
    });
  });
}
