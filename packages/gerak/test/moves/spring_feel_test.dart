import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

final class _UnusedWorld implements World {
  const _UnusedWorld();

  @override
  Pose poseOf(Identified element, double time) =>
      throw StateError('spring moves do not read world poses');
}

void main() {
  group(SpringOptions, () {
    group('feel', () {
      test('uses 500 ms and 0.0 bounce by default', () {
        final options = SpringOptions.feel();
        const expectedSeconds = 0.5;
        const expectedStiffness =
            (4 * math.pi * math.pi) / (expectedSeconds * expectedSeconds);
        final expectedDamping = 2.0 * math.sqrt(expectedStiffness);

        expect(options.stiffness, closeTo(expectedStiffness, 1e-12));
        expect(options.damping, closeTo(expectedDamping, 1e-12));
      });

      test('matches Flutter critically damped formula when bounce is 0', () {
        final options = SpringOptions.feel(ms: 350, bounce: 0);
        const seconds = 0.35;
        const expectedStiffness = (4 * math.pi * math.pi) / (seconds * seconds);
        final expectedDamping = 2.0 * math.sqrt(expectedStiffness);

        expect(options.stiffness, closeTo(expectedStiffness, 1e-12));
        expect(options.damping, closeTo(expectedDamping, 1e-12));
      });

      test('matches Flutter under-damped formula when bounce is above 0', () {
        final options = SpringOptions.feel(ms: 400, bounce: 0.25);
        const seconds = 0.4;
        const expectedStiffness = (4 * math.pi * math.pi) / (seconds * seconds);
        const expectedRatio = 1.0 - 0.25;
        final expectedDamping =
            expectedRatio * 2.0 * math.sqrt(expectedStiffness);

        expect(options.stiffness, closeTo(expectedStiffness, 1e-12));
        expect(options.damping, closeTo(expectedDamping, 1e-12));
      });

      test('matches Flutter over-damped formula when bounce is below 0', () {
        final options = SpringOptions.feel(ms: 600, bounce: -0.5);
        const seconds = 0.6;
        const expectedStiffness = (4 * math.pi * math.pi) / (seconds * seconds);
        const expectedRatio = 1.0 / (-0.5 + 1.0);
        final expectedDamping =
            expectedRatio * 2.0 * math.sqrt(expectedStiffness);

        expect(options.stiffness, closeTo(expectedStiffness, 1e-12));
        expect(options.damping, closeTo(expectedDamping, 1e-12));
      });

      test('throws $RangeError when ms is 0 or negative', () {
        expect(() => SpringOptions.feel(ms: 0), throwsA(isA<RangeError>()));
        expect(() => SpringOptions.feel(ms: -200), throwsA(isA<RangeError>()));
      });

      test('throws $RangeError when ms is NaN or infinite', () {
        expect(
          () => SpringOptions.feel(ms: double.nan),
          throwsA(isA<RangeError>()),
        );
        expect(
          () => SpringOptions.feel(ms: double.infinity),
          throwsA(isA<RangeError>()),
        );
        expect(
          () => SpringOptions.feel(ms: double.negativeInfinity),
          throwsA(isA<RangeError>()),
        );
      });

      test('throws $RangeError when bounce is at or below -1', () {
        expect(
          () => SpringOptions.feel(bounce: -1.0),
          throwsA(isA<RangeError>()),
        );
        expect(
          () => SpringOptions.feel(bounce: -1.5),
          throwsA(isA<RangeError>()),
        );
      });

      test('throws $RangeError when bounce is at or above 1', () {
        expect(
          () => SpringOptions.feel(bounce: 1.0),
          throwsA(isA<RangeError>()),
        );
        expect(
          () => SpringOptions.feel(bounce: 1.2),
          throwsA(isA<RangeError>()),
        );
      });

      test('throws $RangeError when bounce is NaN or infinite', () {
        expect(
          () => SpringOptions.feel(bounce: double.nan),
          throwsA(isA<RangeError>()),
        );
        expect(
          () => SpringOptions.feel(bounce: double.infinity),
          throwsA(isA<RangeError>()),
        );
        expect(
          () => SpringOptions.feel(bounce: double.negativeInfinity),
          throwsA(isA<RangeError>()),
        );
      });
    });

    group('settlesIn', () {
      test(
        'returns perceptual ms matching feel duration for non-negative bounce',
        () {
          final critical = SpringOptions.feel(ms: 420, bounce: 0);
          final bouncy = SpringOptions.feel(ms: 420, bounce: 0.35);

          expect(critical.settlesIn, closeTo(420, 1e-9));
          expect(bouncy.settlesIn, closeTo(420, 1e-9));
        },
      );

      test('remains continuous across critical damping at ratio 0.9999, 1.0, and 1.0001', () {
        const stiffness = 400.0;
        final natural = math.sqrt(stiffness);
        final under = SpringOptions(
          stiffness: stiffness,
          damping: 0.9999 * 2 * natural,
        );
        final critical = SpringOptions(
          stiffness: stiffness,
          damping: 1.0 * 2 * natural,
        );
        final over = SpringOptions(
          stiffness: stiffness,
          damping: 1.0001 * 2 * natural,
        );

        expect(under.settlesIn, closeTo(critical.settlesIn, 1e-9));
        expect(over.settlesIn, greaterThan(critical.settlesIn));
        // At ratio = 1 + eps, ratio + sqrt(ratio^2 - 1) ~ 1 + sqrt(2 * eps) ~ 1.01414.
        expect(
          over.settlesIn,
          closeTo(
            critical.settlesIn * (1.0001 + math.sqrt(1.0001 * 1.0001 - 1)),
            1e-9,
          ),
        );
        expect(
          (over.settlesIn - critical.settlesIn) / critical.settlesIn,
          lessThan(0.02),
        );
      });

      test('grows longer for over-damped springs as damping increases', () {
        final mildOver = SpringOptions.feel(ms: 400, bounce: -0.2);
        final heavyOver = SpringOptions.feel(ms: 400, bounce: -0.6);

        expect(mildOver.settlesIn, greaterThan(400));
        expect(heavyOver.settlesIn, greaterThan(mildOver.settlesIn));
      });

      test('differs from exact springLanding 1e-4 threshold duration', () {
        final bouncy = SpringOptions.feel(ms: 500, bounce: 0.3);
        final landing = springLanding(1, 0, bouncy);

        expect(bouncy.settlesIn, closeTo(500, 1e-9));
        expect(landing, isNot(closeTo(bouncy.settlesIn, 50)));
        expect(landing, greaterThan(bouncy.settlesIn));

        const undamped = SpringOptions(stiffness: 100, damping: 0);
        expect(undamped.settlesIn.isFinite, isTrue);
        expect(springLanding(1, 0, undamped), equals(double.infinity));
      });

      test('throws $RangeError when stiffness or damping is invalid', () {
        expect(
          () => const SpringOptions(stiffness: 0, damping: 10).settlesIn,
          throwsA(isA<RangeError>()),
        );
        expect(
          () => const SpringOptions(stiffness: -5, damping: 10).settlesIn,
          throwsA(isA<RangeError>()),
        );
        expect(
          () =>
              const SpringOptions(stiffness: double.nan, damping: 10).settlesIn,
          throwsA(isA<RangeError>()),
        );
        expect(
          () => const SpringOptions(stiffness: 100, damping: -1).settlesIn,
          throwsA(isA<RangeError>()),
        );
        expect(
          () => const SpringOptions(
            stiffness: 100,
            damping: double.nan,
          ).settlesIn,
          throwsA(isA<RangeError>()),
        );
      });
    });

    group('spring parameter in moves', () {
      late World world;
      late Start origin;
      late SpringOptions customSpring;

      setUp(() {
        world = const _UnusedWorld();
        origin = const Start(
          at: 0,
          pose: {'x': 0, 'y': 0},
          speed: {'x': 0, 'y': 0},
          mode: LaneMode.replace,
        );
        customSpring = SpringOptions.feel(ms: 300, bounce: 0.25);
      });

      test(
        'springTo uses provided $SpringOptions and allows stiffness or damping overrides',
        () {
          final withToken = SpringToParams(
            to: const {'x': 100},
            spring: customSpring,
          );
          final withRaw = SpringToParams(
            to: const {'x': 100},
            stiffness: customSpring.stiffness,
            damping: customSpring.damping,
          );

          for (final t in [16.0, 60.0, 140.0, 260.0]) {
            expect(
              springTo(t, origin, withToken, world),
              equals(springTo(t, origin, withRaw, world)),
            );
          }

          final overrideStiffness = SpringToParams(
            to: const {'x': 100},
            spring: customSpring,
            stiffness: 900,
          );
          final expectedStiffnessOverride = SpringToParams(
            to: const {'x': 100},
            stiffness: 900,
            damping: customSpring.damping,
          );
          expect(
            springTo(50, origin, overrideStiffness, world),
            equals(springTo(50, origin, expectedStiffnessOverride, world)),
          );

          final overrideDamping = SpringToParams(
            to: const {'x': 100},
            spring: customSpring,
            damping: 45,
          );
          final expectedDampingOverride = SpringToParams(
            to: const {'x': 100},
            stiffness: customSpring.stiffness,
            damping: 45,
          );
          expect(
            springTo(50, origin, overrideDamping, world),
            equals(springTo(50, origin, expectedDampingOverride, world)),
          );
        },
      );

      test(
        'kick uses provided $SpringOptions and allows stiffness or damping overrides',
        () {
          final withToken = KickParams(
            speed: const {'x': 300},
            spring: customSpring,
          );
          final withRaw = KickParams(
            speed: const {'x': 300},
            stiffness: customSpring.stiffness,
            damping: customSpring.damping,
          );

          for (final t in [16.0, 60.0, 140.0]) {
            expect(
              kick(t, origin, withToken, world),
              equals(kick(t, origin, withRaw, world)),
            );
          }

          final overrideBoth = KickParams(
            speed: const {'x': 300},
            spring: customSpring,
            stiffness: 500,
            damping: 35,
          );
          const expectedOverrideBoth = KickParams(
            speed: {'x': 300},
            stiffness: 500,
            damping: 35,
          );
          expect(
            kick(50, origin, overrideBoth, world),
            equals(kick(50, origin, expectedOverrideBoth, world)),
          );
        },
      );

      test(
        'shift uses provided $SpringOptions and allows stiffness or damping overrides',
        () {
          final withToken = ShiftParams(x: 80, y: -40, spring: customSpring);
          final withRaw = ShiftParams(
            x: 80,
            y: -40,
            stiffness: customSpring.stiffness,
            damping: customSpring.damping,
          );

          for (final t in [16.0, 60.0, 140.0]) {
            expect(
              shift(t, origin, withToken, world),
              equals(shift(t, origin, withRaw, world)),
            );
          }

          final overrideDamping = ShiftParams(
            x: 80,
            spring: customSpring,
            damping: 50,
          );
          final expectedOverrideDamping = ShiftParams(
            x: 80,
            stiffness: customSpring.stiffness,
            damping: 50,
          );
          expect(
            shift(50, origin, overrideDamping, world),
            equals(shift(50, origin, expectedOverrideDamping, world)),
          );
        },
      );
    });
  });
}
