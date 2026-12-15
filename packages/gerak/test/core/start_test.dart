import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

const Pose rest = {'x': 0};

Move<Object?> capture(List<Start> into, Pose pose) =>
    Move<Object?>((t, start, _, _) {
      if (into.isEmpty || !identical(into.last, start)) into.add(start);
      return t > 100 ? null : Pose.of(pose);
    });

void main() {
  group("E87: a run's start carries every key its move returns", () {
    test('starts a key nothing has written at its identity, with speed 0', () {
      final b = bench();
      final starts = <Start>[];
      final el = b.engine.element(Node('pill'), rest);
      el.run(capture(starts, {'scale': 2, 'opacity': 0.5, 'y': 3}), null);
      drive(b.clock, everyMs(0, 20));

      final start = starts.last;
      expect(start.pose, equals({'scale': 1, 'opacity': 1, 'y': 0}));
      expect(start.speed, equals({'scale': 0, 'opacity': 0, 'y': 0}));
    });

    test("gives the start its lane's mode", () {
      final b = bench();
      final starts = <Start>[];
      final el = b.engine.element(Node('pill'), rest);
      el.lane('tap', mode: LaneMode.add);
      el.run(capture(starts, {'x': 1}), null);
      el.run(capture(starts, {'scale': 1}), null, lane: 'tap');
      drive(b.clock, everyMs(0, 20));

      expect(
        ({for (final start in starts) start.mode.name}.toList()..sort()),
        equals(['add', 'replace']),
      );
    });

    final cases = <(String, void Function(Element<Node> el))>[
      (
        'kick',
        (el) =>
            el.run(kick, const KickParams(speed: {'scale': 4}), lane: 'tap'),
      ),
      (
        'oscillate',
        (el) => el.run(
          oscillate,
          const OscillateParams(by: {'scale': 0.1}, ms: 400),
          lane: 'tap',
        ),
      ),
      (
        'springTo',
        (el) => el.run(springTo, const SpringToParams(to: {'scale': 1.2})),
      ),
    ];
    for (final (name, start) in cases) {
      test(
        'a $name on scale with no scale in the rest pose begins at 1 and moves without a jump',
        () {
          final b = bench();
          final node = Node('pill');
          final el = b.engine.element(node, rest);
          el.lane('tap', mode: LaneMode.add);
          start(el);
          final times = everyMs(0, 300);
          drive(b.clock, times);

          final scales = track(b.writer, node, 'scale', times, {'scale': 1});
          expect(scales[0], closeTo(1, 5e-7));
          expect(scales.reduce(math.min), greaterThan(0.5));
          expect(largestStep(scales), lessThan(0.05));
        },
      );
    }

    test("a follow on scale begins at 1 and joins its target's scale", () {
      final b = bench();
      final node = Node('follower');
      final target = b.engine.element(Node('lead'), {'x': 0, 'scale': 2});
      final el = b.engine.element(node, rest);
      el.run(
        follow,
        FollowParams(target: target, props: const ['scale'], ms: 200),
      );
      final times = everyMs(0, 300);
      drive(b.clock, times);

      final scales = track(b.writer, node, 'scale', times, {'scale': 1});
      expect(scales[0], closeTo(1, 5e-7));
      expect(scales.last, closeTo(2, 5e-7));
      expect(largestStep(scales), lessThan(0.05));
    });
  });

  group("E88: a kick with no rest settles by its lane's mode", () {
    test('two kicks 120 ms apart on scale in an add lane settle at 1', () {
      final b = bench();
      final node = Node('pill');
      final el = b.engine.element(node, rest);
      el.lane('tap', mode: LaneMode.add);
      final script = <double, void Function()>{
        0: () =>
            el.run(kick, const KickParams(speed: {'scale': 4}), lane: 'tap'),
        120: () =>
            el.run(kick, const KickParams(speed: {'scale': 4}), lane: 'tap'),
      };
      final times = everyMs(0, 3000);
      drive(b.clock, times, script);

      expect(
        track(b.writer, node, 'scale', [3000], {'scale': 1})[0],
        closeTo(1, 5e-7),
      );
    });

    test('a kick in a replace lane settles where it began', () {
      final b = bench();
      final node = Node('card');
      final el = b.engine.element(node, {'x': 0, 'rotate': 5});
      el.run(kick, const KickParams(speed: {'rotate': 90}));
      final times = everyMs(0, 3000);
      drive(b.clock, times);

      expect(track(b.writer, node, 'rotate', [3000], {})[0], closeTo(5, 5e-7));
    });
  });
}
