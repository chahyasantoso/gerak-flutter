import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/src/core/compose.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

const _morphKeys = [
  'width',
  'height',
  'radius',
  'radiusTL',
  'radiusTR',
  'radiusBR',
  'radiusBL',
];

void main() {
  group('container-transform pose keys lane semantics', () {
    test('all morph keys are additive with identity 0', () {
      for (final key in _morphKeys) {
        expect(multiplies(key), isFalse, reason: '$key must be additive');
        expect(identity(key), 0.0, reason: '$key identity must be 0');
      }
    });

    test('replace mode sets at weight 1.0 and interpolates at weight 0.5', () {
      final below = <String, double>{
        for (var i = 0; i < _morphKeys.length; i += 1)
          _morphKeys[i]: 10.0 * (i + 1),
      };
      final own = <String, double>{
        for (var i = 0; i < _morphKeys.length; i += 1)
          _morphKeys[i]: 50.0 * (i + 1),
      };

      final full = applyLane(below, own, LaneMode.replace, 1.0);
      final half = applyLane(below, own, LaneMode.replace, 0.5);
      final fromEmpty = applyLane(const {}, own, LaneMode.replace, 0.5);

      for (var i = 0; i < _morphKeys.length; i += 1) {
        final key = _morphKeys[i];
        expect(full[key], closeTo(own[key]!, 1e-9), reason: 'full $key');
        expect(
          half[key],
          closeTo((below[key]! + own[key]!) / 2, 1e-9),
          reason: 'half $key',
        );
        expect(
          fromEmpty[key],
          closeTo(own[key]! * 0.5, 1e-9),
          reason: 'half from identity $key',
        );
      }
    });

    test('add mode adds signed offsets scaled by weight 0.5 and 1.0', () {
      final below = <String, double>{
        'width': 120,
        'height': 80,
        'radius': 16,
        'radiusTL': 12,
        'radiusTR': 12,
        'radiusBR': 8,
        'radiusBL': 8,
      };
      final delta = <String, double>{
        'width': 40,
        'height': -20,
        'radius': 8,
        'radiusTL': -4,
        'radiusTR': 6,
        'radiusBR': -2,
        'radiusBL': 10,
      };

      final full = applyLane(below, delta, LaneMode.add, 1.0);
      final half = applyLane(below, delta, LaneMode.add, 0.5);
      final fromEmpty = applyLane(const {}, delta, LaneMode.add, 0.5);

      for (final key in _morphKeys) {
        expect(
          full[key],
          closeTo(below[key]! + delta[key]!, 1e-9),
          reason: 'add weight 1.0 $key',
        );
        expect(
          half[key],
          closeTo(below[key]! + delta[key]! * 0.5, 1e-9),
          reason: 'add weight 0.5 $key',
        );
        expect(
          fromEmpty[key],
          closeTo(delta[key]! * 0.5, 1e-9),
          reason: 'add from identity $key',
        );
      }
    });
  });

  group('checkMotion size and radius groups', () {
    test('smooth container morph is clean on size and radius groups', () {
      MotionInputs smoothMorph<N>(MotionScene<N> scene) {
        final box = scene.engine.element(scene.node('card'), const {
          'width': 80,
          'height': 60,
          'radiusTL': 12,
          'radiusTR': 12,
          'radiusBR': 12,
          'radiusBL': 12,
        });
        return {
          'expand': () => box.run(
            easeTo,
            const EaseToParams(
              to: {
                'width': 320,
                'height': 240,
                'radiusTL': 28,
                'radiusTR': 28,
                'radiusBR': 4,
                'radiusBL': 4,
              },
              ms: 360,
            ),
          ),
        };
      }

      final report = checkMotion(
        smoothMorph,
        const MotionScript(
          bursts: [
            [CallStep('expand')],
          ],
        ),
      );
      expect(report.clean, isTrue, reason: '$report');
      expect(report.jumps, isEmpty);
    });

    test('sudden width/height jump is flagged under the size group', () {
      final jumpSize = Move<void>((t, start, _, _) {
        if (t > 320) return null;
        final u = (t / 300).clamp(0.0, 1.0);
        final leap = t >= 150 ? 120.0 : 0.0;
        return {'width': 80 + 40 * u + leap, 'height': 60 + 20 * u + leap / 2};
      }, name: 'jumpSize');

      MotionInputs motion<N>(MotionScene<N> scene) {
        final box = scene.engine.element(scene.node('card'), const {
          'width': 80,
          'height': 60,
        });
        return {'go': () => box.run(jumpSize, null)};
      }

      final report = checkMotion(
        motion,
        const MotionScript(
          bursts: [
            [CallStep('go')],
          ],
        ),
      );
      expect(report.clean, isFalse);
      expect(
        report.jumps.any((line) => line.startsWith('card size jumps')),
        isTrue,
        reason: 'expected size group jump, got: ${report.jumps}',
      );
    });

    test('sudden corner-radius jump is flagged under the radius group', () {
      final jumpRadius = Move<void>((t, start, _, _) {
        if (t > 320) return null;
        final u = (t / 300).clamp(0.0, 1.0);
        final leap = t >= 150 ? 24.0 : 0.0;
        return {
          'radiusTL': 8 + 4 * u + leap,
          'radiusTR': 8 + 4 * u + leap,
          'radiusBR': 8 + 4 * u,
          'radiusBL': 8 + 4 * u,
        };
      }, name: 'jumpRadius');

      MotionInputs motion<N>(MotionScene<N> scene) {
        final box = scene.engine.element(scene.node('card'), const {
          'radiusTL': 8,
          'radiusTR': 8,
          'radiusBR': 8,
          'radiusBL': 8,
        });
        return {'go': () => box.run(jumpRadius, null)};
      }

      final report = checkMotion(
        motion,
        const MotionScript(
          bursts: [
            [CallStep('go')],
          ],
        ),
      );
      expect(report.clean, isFalse);
      expect(
        report.jumps.any((line) => line.startsWith('card radius jumps')),
        isTrue,
        reason: 'expected radius group jump, got: ${report.jumps}',
      );
    });

    test('uniform radius jump is also measured in the radius group', () {
      final jumpUniform = Move<void>((t, start, _, _) {
        if (t > 320) return null;
        final u = (t / 300).clamp(0.0, 1.0);
        return {'radius': 4 + 4 * u + (t >= 150 ? 28.0 : 0.0)};
      }, name: 'jumpUniform');

      MotionInputs motion<N>(MotionScene<N> scene) {
        final box = scene.engine.element(scene.node('pill'), const {
          'radius': 4,
        });
        return {'go': () => box.run(jumpUniform, null)};
      }

      final report = checkMotion(
        motion,
        const MotionScript(
          bursts: [
            [CallStep('go')],
          ],
        ),
      );
      expect(report.clean, isFalse);
      expect(
        report.jumps.any((line) => line.startsWith('pill radius jumps')),
        isTrue,
        reason: 'expected radius group jump, got: ${report.jumps}',
      );
    });

    test('ElementLimits thresholds apply to size and radius groups', () {
      final jumpBoth = Move<void>((t, start, _, _) {
        if (t > 220) return null;
        final leap = t >= 100 ? 30.0 : 0.0;
        return {'width': 100 + leap, 'height': 100, 'radius': 8 + leap / 3};
      }, name: 'jumpBoth');

      MotionInputs motion<N>(MotionScene<N> scene) {
        final box = scene.engine.element(scene.node('card'), const {
          'width': 100,
          'height': 100,
          'radius': 8,
        });
        return {'go': () => box.run(jumpBoth, null)};
      }

      final report = checkMotion(
        motion,
        const MotionScript(
          bursts: [
            [CallStep('go')],
          ],
          limits: {
            'card': ElementLimits(groups: {'size': 50, 'radius': 20}),
          },
        ),
      );
      expect(report.clean, isTrue, reason: '$report');
    });
  });
}
