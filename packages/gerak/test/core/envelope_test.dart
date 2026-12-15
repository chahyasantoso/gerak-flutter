import 'package:gerak/src/core/envelope.dart';
import 'package:test/test.dart';

const double none = double.negativeInfinity;

/// An envelope's fields, for whole-value comparison.
List<Object> fields(Envelope e) => [e.weight, e.epoch, e.fading];

void main() {
  group("a lane's release envelope", () {
    test(
      "fades to 0 over the release's ms, then empties the lane at that time",
      () {
        final events = <FadeEvent>[const ReleaseEvent(100, 200, 0)];

        expect(fields(envelopeAt(events, 99, none)), equals([1, none, false]));
        expect(
          fields(envelopeAt(events, 200, none)),
          equals([0.5, none, true]),
        );
        expect(fields(envelopeAt(events, 300, none)), equals([1, 300, false]));
      },
    );

    test(
      'turns back up at the same rate when a run starts during the fade',
      () {
        final events = <FadeEvent>[
          const ReleaseEvent(100, 200, 0),
          const StartEvent(200, 1),
        ];

        expect(envelopeAt(events, 250, none).weight, closeTo(0.75, 5e-13));
        expect(fields(envelopeAt(events, 300, none)), equals([1, none, false]));
      },
    );

    test('leaves a run started after the lane emptied at full weight', () {
      final events = <FadeEvent>[
        const ReleaseEvent(0, 100, 0),
        const StartEvent(150, 1),
      ];

      expect(fields(envelopeAt(events, 200, none)), equals([1, 100, false]));
    });

    test('empties the lane at once for a release of 0 ms', () {
      final events = <FadeEvent>[const ReleaseEvent(40, 0, 0)];

      expect(fields(envelopeAt(events, 40, none)), equals([1, 40, false]));
    });
  });
}
