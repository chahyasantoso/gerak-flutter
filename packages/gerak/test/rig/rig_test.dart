import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/rig.dart';
import 'package:test/test.dart';

const rad = math.pi / 180;

({ManualClock clock, CollectingWriter<String> writer, Engine<String> engine})
_scene() {
  final clock = ManualClock(0);
  final writer = CollectingWriter<String>(clock);
  final engine = createEngine(clock: clock, writer: writer);
  return (clock: clock, writer: writer, engine: engine);
}

String _same(String name) => name;

double _dist(Pose? a, double x, double y) => math.sqrt(
  math.pow((a?['x'] ?? 0) - x, 2) + math.pow((a?['y'] ?? 0) - y, 2),
);

void main() {
  test('forward kinematics for a 3-joint chain at rest, with keys, and with the driver moved', () {
    final s = _scene();
    final driver = s.engine.element('driver', {
      'x': 10.0,
      'y': 20.0,
      'rotate': 30.0,
      'a': 0.0,
      'b': 0.0,
      'c': 0.0,
    });
    final joints = rig(
      s.engine,
      driver,
      const RigSpec<String>(
        joints: [
          Joint(name: 'a', length: 10, rest: 0),
          Joint(name: 'b', parent: 'a', length: 20, rest: 60),
          Joint(name: 'c', parent: 'b', length: 5, rest: -90),
        ],
      ),
      _same,
    );
    expect(joints.keys, ['a', 'b', 'c']);

    final ax0 = 10 + 10 * math.cos(30 * rad);
    final ay0 = 20 + 10 * math.sin(30 * rad);
    final bx0 = ax0 + 20 * math.cos(90 * rad);
    final by0 = ay0 + 20 * math.sin(90 * rad);
    final cx0 = bx0 + 5;
    final cy0 = by0;
    final pa0 = s.writer.poseAt('a', 0)!;
    final pb0 = s.writer.poseAt('b', 0)!;
    final pc0 = s.writer.poseAt('c', 0)!;
    expect(pa0['x'], closeTo(ax0, 1e-6));
    expect(pa0['y'], closeTo(ay0, 1e-6));
    expect(pa0['rotate'], closeTo(30, 1e-6));
    expect(pb0['x'], closeTo(bx0, 1e-6));
    expect(pb0['y'], closeTo(by0, 1e-6));
    expect(pb0['rotate'], closeTo(90, 1e-6));
    expect(pc0['x'], closeTo(cx0, 1e-6));
    expect(pc0['y'], closeTo(cy0, 1e-6));
    expect(pc0['rotate'], closeTo(0, 1e-6));

    driver.run(
      easeTo,
      const EaseToParams(
        to: {'x': 5, 'y': -5, 'rotate': 10, 'a': 20, 'b': 30, 'c': 45},
        ms: 100,
      ),
    );
    s.clock.to(100);

    final ax1 = 5 + 10 * math.cos(30 * rad);
    final ay1 = -5 + 10 * math.sin(30 * rad);
    final bx1 = ax1 + 20 * math.cos(120 * rad);
    final by1 = ay1 + 20 * math.sin(120 * rad);
    final cx1 = bx1 + 5 * math.cos(75 * rad);
    final cy1 = by1 + 5 * math.sin(75 * rad);
    final pc1 = s.writer.poseAt('c', 100)!;
    expect(pc1['x'], closeTo(cx1, 1e-6));
    expect(pc1['y'], closeTo(cy1, 1e-6));
    expect(pc1['rotate'], closeTo(75, 1e-6));
  });

  test('reachable two-bone IK lands within 1e-6 for cw and ccw, with mirrored elbows', () {
    ({Pose? upper, Pose? lower}) solve(Bend bend) {
      final s = _scene();
      final driver = s.engine.element('driver', {
        'x': 0.0,
        'y': 0.0,
        'rotate': 0.0,
      });
      rig(
        s.engine,
        driver,
        RigSpec<String>(
          joints: const [
            Joint(name: 'upper', length: 50, rest: 0),
            Joint(name: 'lower', parent: 'upper', length: 40, rest: 0),
          ],
          ik: TwoBoneIk(
            upper: 'upper',
            lower: 'lower',
            target: const IkTarget.point(60, 0),
            bend: bend,
          ),
        ),
        _same,
      );
      return (
        upper: s.writer.poseAt('upper', 0),
        lower: s.writer.poseAt('lower', 0),
      );
    }

    final cw = solve(Bend.cw);
    final ccw = solve(Bend.ccw);
    expect(_dist(cw.lower, 60, 0), lessThan(1e-6));
    expect(_dist(ccw.lower, 60, 0), lessThan(1e-6));
    expect(cw.upper!['x'], closeTo(ccw.upper!['x']!, 1e-6));
    expect(cw.upper!['y'], closeTo(-ccw.upper!['y']!, 1e-6));
    expect(cw.upper!['y']!.abs(), greaterThan(10));
  });

  test('unreachable IK targets, too far and too near, leave the chain straight toward the target', () {
    ({Pose upper, Pose lower}) runCase(double x, double y) {
      final s = _scene();
      final driver = s.engine.element('driver', {
        'x': 0.0,
        'y': 0.0,
        'rotate': 0.0,
      });
      rig(
        s.engine,
        driver,
        RigSpec<String>(
          joints: const [
            Joint(name: 'upper', length: 50, rest: 0),
            Joint(name: 'lower', parent: 'upper', length: 30, rest: 0),
          ],
          ik: TwoBoneIk(
            upper: 'upper',
            lower: 'lower',
            target: IkTarget.point(x, y),
            bend: Bend.cw,
          ),
        ),
        _same,
      );
      return (
        upper: s.writer.poseAt('upper', 0)!,
        lower: s.writer.poseAt('lower', 0)!,
      );
    }

    final far = runCase(100, 100);
    expect(far.upper['rotate'], closeTo(45, 1e-6));
    expect(far.lower['rotate'], closeTo(45, 1e-6));
    expect(far.lower['x'], closeTo(80 * math.cos(45 * rad), 1e-6));
    expect(far.lower['y'], closeTo(80 * math.sin(45 * rad), 1e-6));

    final near = runCase(0, 10);
    expect(near.upper['rotate'], closeTo(90, 1e-6));
    expect(near.lower['rotate'], closeTo(90, 1e-6));
    expect(near.lower['x'], closeTo(0, 1e-6));
    expect(near.lower['y'], closeTo(80, 1e-6));
  });

  test('tracks a moving element target each tick', () {
    final s = _scene();
    final driver = s.engine.element('driver', {
      'x': 0.0,
      'y': 0.0,
      'rotate': 0.0,
    });
    final target = s.engine.element('target', {'x': 50.0, 'y': 20.0});
    rig(
      s.engine,
      driver,
      RigSpec<String>(
        joints: const [
          Joint(name: 'upper', length: 50, rest: 0),
          Joint(name: 'lower', parent: 'upper', length: 50, rest: 0),
        ],
        ik: TwoBoneIk(
          upper: 'upper',
          lower: 'lower',
          target: IkTarget.element(target),
          bend: Bend.ccw,
        ),
      ),
      _same,
    );
    target.run(easeTo, const EaseToParams(to: {'x': 30, 'y': 60}, ms: 200));
    for (final t in [0.0, 50.0, 100.0, 150.0, 200.0]) {
      s.clock.to(t);
      final pt = s.writer.poseAt('target', t);
      final pl = s.writer.poseAt('lower', t);
      expect(pt, isNotNull);
      expect(pl, isNotNull);
      expect(_dist(pl, pt!['x']!, pt['y']!), lessThan(1e-6));
    }
  });

  test(
    'gives identical joint poses across timeline seeks in different orders',
    () {
      void build(Engine<String> engine) {
        final driver = engine.element('driver', {
          'x': 0.0,
          'y': 0.0,
          'rotate': 0.0,
          'hip': 0.0,
        });
        final target = engine.element('target', {'x': 60.0, 'y': 10.0});
        driver.run(
          easeTo,
          const EaseToParams(to: {'x': 20, 'hip': 15}, ms: 300),
        );
        target.run(easeTo, const EaseToParams(to: {'x': 40, 'y': 50}, ms: 300));
        rig(
          engine,
          driver,
          RigSpec<String>(
            joints: const [
              Joint(name: 'hip', length: 20, rest: -90),
              Joint(name: 'upper', parent: 'hip', length: 50, rest: 0),
              Joint(name: 'lower', parent: 'upper', length: 45, rest: 0),
            ],
            ik: TwoBoneIk(
              upper: 'upper',
              lower: 'lower',
              target: IkTarget.element(target),
              bend: Bend.cw,
            ),
          ),
          _same,
        );
      }

      Map<String, Pose?> sampleAt(List<double> seeks) {
        final clock = ManualClock(0);
        final writer = CollectingWriter<String>(clock);
        final tl = createTimeline<String>(
          clock: clock,
          writer: writer,
          ms: 400,
          build: build,
        );
        for (final s in seeks) {
          tl.seek(s);
        }
        return {
          for (final name in ['hip', 'upper', 'lower'])
            name: writer.poseAt(name, double.infinity),
        };
      }

      final a = sampleAt([180]);
      final b = sampleAt([350, 50, 180]);
      expect(a['lower'], isNotNull);
      expect(b, a);
    },
  );

  test("throws a RangeError starting with 'rig:' for invalid specs", () {
    final s = _scene();
    final driver = s.engine.element('driver', {'x': 0.0, 'y': 0.0});
    void expectRigError(RigSpec<String> spec) {
      expect(
        () => rig(s.engine, driver, spec, _same),
        throwsA(
          isA<RangeError>().having(
            (e) => e.message.toString(),
            'message',
            startsWith('rig:'),
          ),
        ),
      );
    }

    expectRigError(
      const RigSpec(
        joints: [
          Joint(name: 'a', length: 10, rest: 0),
          Joint(name: 'a', length: 10, rest: 0),
        ],
      ),
    );
    expectRigError(
      const RigSpec(
        joints: [Joint(name: 'a', parent: 'missing', length: 10, rest: 0)],
      ),
    );
    expectRigError(
      const RigSpec(
        joints: [
          Joint(name: 'child', parent: 'parent', length: 10, rest: 0),
          Joint(name: 'parent', length: 10, rest: 0),
        ],
      ),
    );
    expectRigError(
      const RigSpec(joints: [Joint(name: 'a', length: -1, rest: 0)]),
    );
    expectRigError(
      const RigSpec(
        joints: [Joint(name: 'a', length: double.nan, rest: 0)],
      ),
    );
    expectRigError(
      const RigSpec(
        joints: [Joint(name: 'a', length: 10, rest: double.infinity)],
      ),
    );
    expectRigError(
      const RigSpec(
        joints: [Joint(name: 'a', length: 10, rest: 0)],
        ik: TwoBoneIk(
          upper: 'missing',
          lower: 'a',
          target: IkTarget.point(5, 0),
          bend: Bend.cw,
        ),
      ),
    );
    expectRigError(
      const RigSpec(
        joints: [Joint(name: 'a', length: 10, rest: 0)],
        ik: TwoBoneIk(
          upper: 'a',
          lower: 'missing',
          target: IkTarget.point(5, 0),
          bend: Bend.cw,
        ),
      ),
    );
    expectRigError(
      const RigSpec(
        joints: [
          Joint(name: 'a', length: 10, rest: 0),
          Joint(name: 'b', length: 10, rest: 0),
        ],
        ik: TwoBoneIk(
          upper: 'a',
          lower: 'b',
          target: IkTarget.point(5, 0),
          bend: Bend.cw,
        ),
      ),
    );
  });
}
