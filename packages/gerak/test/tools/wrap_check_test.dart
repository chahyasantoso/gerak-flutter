import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

void main() {
  group('checkMotion modulo-aware settledOff', () {
    test('treats congruent wrapped angles (370 vs 10 mod 360) as clean for springTo', () {
      // Slow pass: 0 -> 170 (settles at 170) -> 350 (shortest from 170 is 350) -> 10 (shortest from 350 is 370).
      // Overlapping pass: triggers 170, then 350 after 16 ms (still near 0, shortest to 350 is -10),
      // then 10 after 16 ms (shortest from near 0 is 10). Settled poses are 370 vs 10 (congruent mod 360!).
      MotionInputs motion<N>(MotionScene<N> scene) {
        final dial = scene.engine.element(scene.node('dial'), {'rotate': 0});
        return {
          'turn': (double deg) {
            dial.run(
              springTo,
              SpringToParams(to: {'rotate': deg}, wrap: const {'rotate': 360}),
            );
          },
        };
      }

      const script = MotionScript(
        bursts: [
          [
            CallStep('turn', args: [170.0]),
            CallStep('turn', args: [350.0], after: 16),
            CallStep('turn', args: [10.0], after: 16),
          ],
        ],
      );

      final report = checkMotion(motion, script);
      expect(report.settledOff, isEmpty);
      expect(report.errors, isEmpty);
      expect(report.clean, isTrue);
    });

    test(
      'treats congruent wrapped angles as clean for easeTo and run.change()',
      () {
        MotionInputs motion<N>(MotionScene<N> scene) {
          final dial = scene.engine.element(scene.node('dial'), {'rotate': 0});
          Run<EaseToParams>? active;
          return {
            'turn': (double deg) {
              final params = EaseToParams(
                to: {'rotate': deg},
                ms: 300,
                wrap: const {'rotate': 360},
              );
              if (active == null) {
                active = dial.run(easeTo, params);
              } else {
                active!.change(params);
              }
            },
          };
        }

        const script = MotionScript(
          bursts: [
            [
              CallStep('turn', args: [170.0]),
              CallStep('turn', args: [350.0], after: 16),
              CallStep('turn', args: [10.0], after: 16),
            ],
          ],
        );

        final report = checkMotion(motion, script);
        expect(report.settledOff, isEmpty);
        expect(report.errors, isEmpty);
        expect(report.clean, isTrue);
      },
    );

    test('treats congruent wrapped angles as clean for snapTo with wrap', () {
      MotionInputs motion<N>(MotionScene<N> scene) {
        final dial = scene.engine.element(scene.node('dial'), {'rotate': 0});
        return {
          'turn': (double deg) {
            dial.run(
              snapTo,
              SnapToParams(key: 'rotate', points: [deg], wrap: 360),
            );
          },
        };
      }

      const script = MotionScript(
        bursts: [
          [
            CallStep('turn', args: [170.0]),
            CallStep('turn', args: [350.0], after: 16),
            CallStep('turn', args: [10.0], after: 16),
          ],
        ],
      );

      final report = checkMotion(motion, script);
      expect(report.settledOff, isEmpty);
      expect(report.errors, isEmpty);
      expect(report.clean, isTrue);
    });

    test('still reports settledOff when wrapped angles settle genuinely apart (40 vs 10 mod 360)', () {
      // Deliberately buggy motion: second call only targets 40 if still moving (overlapping) vs 10 if settled (slow).
      MotionInputs motion<N>(MotionScene<N> scene) {
        final dial = scene.engine.element(scene.node('dial'), {'rotate': 0});
        return {
          'stepA': () {
            dial.run(
              springTo,
              const SpringToParams(to: {'rotate': 100}, wrap: {'rotate': 360}),
            );
          },
          'stepB': () {
            final stillMoving = dial.runs().any(
              (r) => r.state == RunStatus.running,
            );
            dial.run(
              springTo,
              SpringToParams(
                to: {'rotate': stillMoving ? 40 : 10},
                wrap: const {'rotate': 360},
              ),
            );
          },
        };
      }

      const script = MotionScript(
        bursts: [
          [CallStep('stepA'), CallStep('stepB', after: 16)],
        ],
      );

      final report = checkMotion(motion, script);
      expect(report.clean, isFalse);
      expect(report.settledOff, isNotEmpty);
      expect(report.settledOff.first, contains('dial settled off on rotate'));
    });
  });
}
