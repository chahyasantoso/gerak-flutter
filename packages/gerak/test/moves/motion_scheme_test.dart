import 'dart:math' as math;

import 'package:gerak/moves.dart';
import 'package:test/test.dart';

double _dampingRatio(SpringOptions options) =>
    options.damping / (2.0 * math.sqrt(options.stiffness));

void main() {
  group(MotionSpringGroup, () {
    late MotionSpringGroup subject;

    setUp(() {
      subject = const MotionSpringGroup(
        fast: SpringOptions(stiffness: 1000, damping: 60),
        normal: SpringOptions(stiffness: 500, damping: 40),
        slow: SpringOptions(stiffness: 250, damping: 28),
      );
    });

    test('supports compile-time const construction', () {
      const groupA = MotionSpringGroup(
        fast: SpringOptions(stiffness: 1000, damping: 60),
        normal: SpringOptions(stiffness: 500, damping: 40),
        slow: SpringOptions(stiffness: 250, damping: 28),
      );
      const groupB = MotionSpringGroup(
        fast: SpringOptions(stiffness: 1000, damping: 60),
        normal: SpringOptions(stiffness: 500, damping: 40),
        slow: SpringOptions(stiffness: 250, damping: 28),
      );

      expect(identical(groupA, groupB), isTrue);
    });

    group('copyWith', () {
      test('preserves existing springs when no overrides are given', () {
        final copy = subject.copyWith();

        expect(copy.fast, same(subject.fast));
        expect(copy.normal, same(subject.normal));
        expect(copy.slow, same(subject.slow));
      });

      test('replaces fast, normal, and slow springs independently', () {
        const replacement = SpringOptions(stiffness: 999, damping: 55);

        final withFast = subject.copyWith(fast: replacement);
        expect(withFast.fast, same(replacement));
        expect(withFast.normal, same(subject.normal));
        expect(withFast.slow, same(subject.slow));

        final withNormal = subject.copyWith(normal: replacement);
        expect(withNormal.fast, same(subject.fast));
        expect(withNormal.normal, same(replacement));
        expect(withNormal.slow, same(subject.slow));

        final withSlow = subject.copyWith(slow: replacement);
        expect(withSlow.fast, same(subject.fast));
        expect(withSlow.normal, same(subject.normal));
        expect(withSlow.slow, same(replacement));
      });
    });
  });

  group(GerakMotion, () {
    late GerakMotion standard;
    late GerakMotion expressive;

    setUp(() {
      standard = const GerakMotion.standard();
      expressive = const GerakMotion.expressive();
    });

    test('exposes canonical compile-time const defaults and custom const constructor', () {
      const custom = GerakMotion(
        spatial: GerakMotion.standardSpatial,
        effects: GerakMotion.standardEffects,
      );

      expect(identical(standard, GerakMotion.standardDefaults), isTrue);
      expect(identical(expressive, GerakMotion.expressiveDefaults), isTrue);
      expect(identical(custom.spatial, GerakMotion.standardSpatial), isTrue);
      expect(identical(custom.effects, GerakMotion.standardEffects), isTrue);
    });

    group('of', () {
      test(
        'returns matching $GerakMotion for every $MotionSchemeKind variant',
        () {
          for (final kind in MotionSchemeKind.values) {
            final scheme = GerakMotion.of(kind);
            switch (kind) {
              case MotionSchemeKind.standard:
                expect(scheme, same(GerakMotion.standardDefaults));
              case MotionSchemeKind.expressive:
                expect(scheme, same(GerakMotion.expressiveDefaults));
            }
          }
        },
      );
    });

    group('standard', () {
      test(
        'matches Material 3 standard spatial stiffness and damping ratios',
        () {
          expect(standard.spatial.fast.stiffness, equals(1400));
          expect(_dampingRatio(standard.spatial.fast), closeTo(0.9, 1e-9));

          expect(standard.spatial.normal.stiffness, equals(700));
          expect(_dampingRatio(standard.spatial.normal), closeTo(0.9, 1e-9));

          expect(standard.spatial.slow.stiffness, equals(300));
          expect(_dampingRatio(standard.spatial.slow), closeTo(0.9, 1e-9));
        },
      );

      test(
        'allows overriding spatial or effects in const GerakMotion.standard',
        () {
          const customGroup = MotionSpringGroup(
            fast: SpringOptions(stiffness: 1200, damping: 70),
            normal: SpringOptions(stiffness: 600, damping: 50),
            slow: SpringOptions(stiffness: 250, damping: 32),
          );
          const overriddenSpatial = GerakMotion.standard(spatial: customGroup);
          const overriddenEffects = GerakMotion.standard(effects: customGroup);

          expect(overriddenSpatial.spatial, same(customGroup));
          expect(overriddenSpatial.effects, same(GerakMotion.standardEffects));
          expect(overriddenEffects.spatial, same(GerakMotion.standardSpatial));
          expect(overriddenEffects.effects, same(customGroup));
        },
      );
    });

    group('expressive', () {
      test(
        'matches Material 3 expressive spatial stiffness and damping ratios',
        () {
          expect(expressive.spatial.fast.stiffness, equals(800));
          expect(_dampingRatio(expressive.spatial.fast), closeTo(0.6, 1e-9));

          expect(expressive.spatial.normal.stiffness, equals(380));
          expect(_dampingRatio(expressive.spatial.normal), closeTo(0.8, 1e-9));

          expect(expressive.spatial.slow.stiffness, equals(200));
          expect(_dampingRatio(expressive.spatial.slow), closeTo(0.8, 1e-9));
        },
      );

      test(
        'allows overriding spatial or effects in const GerakMotion.expressive',
        () {
          const customGroup = MotionSpringGroup(
            fast: SpringOptions(stiffness: 900, damping: 45),
            normal: SpringOptions(stiffness: 450, damping: 35),
            slow: SpringOptions(stiffness: 220, damping: 25),
          );
          const overriddenSpatial = GerakMotion.expressive(
            spatial: customGroup,
          );
          const overriddenEffects = GerakMotion.expressive(
            effects: customGroup,
          );

          expect(overriddenSpatial.spatial, same(customGroup));
          expect(
            overriddenSpatial.effects,
            same(GerakMotion.expressiveEffects),
          );
          expect(
            overriddenEffects.spatial,
            same(GerakMotion.expressiveSpatial),
          );
          expect(overriddenEffects.effects, same(customGroup));
        },
      );
    });

    group('effects', () {
      test('guarantees critical damping with damping >= 2 * sqrt(stiffness) and zero overshoot', () {
        final effectSprings = <(String, SpringOptions, double)>[
          ('standard.effects.fast', standard.effects.fast, 3800),
          ('standard.effects.normal', standard.effects.normal, 1600),
          ('standard.effects.slow', standard.effects.slow, 800),
          ('expressive.effects.fast', expressive.effects.fast, 3800),
          ('expressive.effects.normal', expressive.effects.normal, 1600),
          ('expressive.effects.slow', expressive.effects.slow, 800),
        ];

        for (final (label, options, expectedStiffness) in effectSprings) {
          expect(options.stiffness, equals(expectedStiffness), reason: label);
          final criticalDamping = 2.0 * math.sqrt(options.stiffness);
          expect(
            options.damping,
            greaterThanOrEqualTo(criticalDamping),
            reason: '$label must satisfy damping >= 2 * sqrt(stiffness)',
          );
          expect(_dampingRatio(options), closeTo(1.0, 1e-9), reason: label);

          // Verify zero overshoot from offset -1 to 0 across dense samples.
          for (var ms = 0; ms <= 500; ms += 2) {
            final state = spring(-1, 0, ms / 1000, options);
            expect(
              state.offset,
              lessThanOrEqualTo(0),
              reason: '$label overshot 0 at ${ms}ms',
            );
          }
        }
      });
    });

    group('copyWith', () {
      test('replaces spatial or effects while preserving omitted group', () {
        const customGroup = MotionSpringGroup(
          fast: SpringOptions(stiffness: 1100, damping: 65),
          normal: SpringOptions(stiffness: 550, damping: 45),
          slow: SpringOptions(stiffness: 275, damping: 30),
        );

        final unchanged = standard.copyWith();
        expect(unchanged.spatial, same(standard.spatial));
        expect(unchanged.effects, same(standard.effects));

        final withSpatial = standard.copyWith(spatial: customGroup);
        expect(withSpatial.spatial, same(customGroup));
        expect(withSpatial.effects, same(standard.effects));

        final withEffects = standard.copyWith(effects: customGroup);
        expect(withEffects.spatial, same(standard.spatial));
        expect(withEffects.effects, same(customGroup));
      });
    });
  });
}
