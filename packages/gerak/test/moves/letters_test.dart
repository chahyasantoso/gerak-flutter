import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

/// Plays [move] with [cue] from [from] on a fresh element, and returns its poses at [times].
List<Pose> _play(
  Move<LetterCue> move,
  LetterCue cue,
  Pose from,
  List<double> times,
) {
  final clock = ManualClock(0);
  final writer = CollectingWriter<String>(clock);
  final engine = createEngine<String>(clock: clock, writer: writer);
  engine.element('a', from).run(move, cue);
  return [
    for (final t in times)
      () {
        clock.to(t);
        return writer.writes.lastWhere((w) => w.node == 'a').pose;
      }(),
  ];
}

void main() {
  final presets = {
    'drop': dropLetters,
    'rise': riseLetters,
    'fade': fadeLetters,
    'typewriter': typewriterLetters,
  };

  for (final MapEntry(key: name, value: moves) in presets.entries) {
    for (final calm in [false, true]) {
      test(
        '$name${calm ? ' (calm)' : ''} comes in from its from pose to rest, and goes out',
        () {
          final from = moves.from(calm: calm);
          expect(from['opacity'], 0, reason: 'a new letter starts unseen');
          final landed = _play(
            moves.letterIn,
            (place: 2, calm: calm, delay: 0),
            from,
            [0, 3000],
          ).last;
          expect(landed['opacity'], closeTo(1, 1e-9));
          expect(landed['y'] ?? 0, closeTo(0, 0.5));
          expect(landed['rotateX'] ?? 0, closeTo(0, 0.5));
          final gone = _play(
            moves.letterOut,
            (place: 2, calm: calm, delay: 0),
            const {'opacity': 1},
            [0, 3000],
          ).last;
          expect(gone['opacity'], closeTo(0, 1e-9));
          expect(moves.outMs(5, calm: calm), greaterThanOrEqualTo(0));
        },
      );
    }

    test('$name holds its from pose through the delay', () {
      final from = moves.from();
      final poses = _play(
        moves.letterIn,
        (place: 0, calm: false, delay: 500),
        from,
        [16, 250, 480],
      );
      for (final pose in poses) {
        expect(pose['opacity'], 0);
      }
    });
  }

  test('rise staggers by place: a later letter is further behind', () {
    Pose at(int place) => _play(
      riseLetters.letterIn,
      (place: place, calm: false, delay: 0),
      riseLetters.from(),
      [0, 200],
    ).last;
    expect(at(0)['opacity']!, greaterThan(at(4)['opacity']!));
  });
}
