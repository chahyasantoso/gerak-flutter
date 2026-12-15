import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

const Pose rest = {'x': 0, 'y': 0};

final class TrackParams {
  final double? until;
  const TrackParams([this.until]);
}

final trackX = Move<TrackParams>((t, _, params, _) {
  final until = params.until;
  return until != null && t > until ? null : {'x': t};
});

Move<SpringToParams> captureSpring(void Function(Start start) onStart) =>
    Move<SpringToParams>((t, start, params, world) {
      if (t == 0) onStart(start);
      return springTo(t, start, params, world);
    });

List<Object?> writesOf(CollectingWriter<Node> writer) => [
  for (final w in writer.writes) [w.time, w.node, w.pose],
];

void main() {
  group('E34: release speed and start sample for value-driven runs', () {
    test('reads speed 2000 when set every 16 ms climbing 2 units per ms', () {
      final b = bench();
      final drag = b.engine.value(0);
      for (final t in [16.0, 32.0, 48.0, 64.0, 80.0]) {
        b.clock.to(t);
        drag.set(t * 2);
      }

      expect(drag.speed, 2000);
      b.clock.to(88);
      expect(drag.speed, 2000);
    });

    test("starts a springTo 8 ms after the last set at the value's speed in start.speed", () {
      final b = bench();
      final node = Node('card');
      final drag = b.engine.value(0);
      final el = b.engine.element(node, rest);
      el.run(trackX, const TrackParams(), time: drag);
      for (final t in [16.0, 32.0, 48.0, 64.0, 80.0]) {
        b.clock.to(t);
        drag.set(t * 2);
      }

      b.clock.to(88);
      Start? captured;
      el.run(
        captureSpring((s) {
          captured = s;
        }),
        const SpringToParams(to: {'x': 300}),
      );

      expect(captured?.pose['x'], 160);
      expect(captured?.speed['x'], closeTo(2000, 5e-7));
    });

    test('reads 0 and starts at rest after being held still for 150 ms', () {
      final b = bench();
      final node = Node('still');
      final drag = b.engine.value(0);
      final el = b.engine.element(node, rest);
      el.run(trackX, const TrackParams(), time: drag);
      for (final t in [16.0, 32.0, 48.0, 64.0, 80.0]) {
        b.clock.to(t);
        drag.set(t * 2);
      }

      b.clock.to(230);
      expect(drag.speed, 0);
      Start? captured;
      el.run(
        captureSpring((s) {
          captured = s;
        }),
        const SpringToParams(to: {'x': 300}),
      );

      expect(captured?.pose['x'], 160);
      expect(captured?.speed['x'], 0);
    });

    test('reads 0 on a single set after 200 ms of stillness', () {
      final b = bench();
      final drag = b.engine.value(0);
      for (final t in [16.0, 32.0, 48.0, 64.0, 80.0]) {
        b.clock.to(t);
        drag.set(t * 2);
      }

      b.clock.to(280);
      drag.set(200);
      expect(drag.speed, 0);
    });

    test('starts without a spike when a set ends a value run and a takeover starts at the same time', () {
      final b = bench();
      final node = Node('ended');
      final drag = b.engine.value(0);
      final el = b.engine.element(node, rest);
      el.run(trackX, const TrackParams(100), time: drag);
      for (final t in [16.0, 32.0, 48.0]) {
        b.clock.to(t);
        drag.set(t * 2);
      }

      b.clock.to(64);
      drag.set(101);
      Start? captured;
      el.run(
        captureSpring((s) {
          captured = s;
        }),
        const SpringToParams(to: {'x': 200}),
      );

      expect(captured?.pose['x'], 96);
      expect(captured?.speed['x'], 0);
    });

    test(
      "hands over a follower of a value-driven leader at the leader's speed",
      () {
        final b = bench();
        final leaderNode = Node('leader');
        final followerNode = Node('follower');
        final drag = b.engine.value(0);
        final leader = b.engine.element(leaderNode, rest);
        final follower = b.engine.element(followerNode, rest);
        leader.run(trackX, const TrackParams(), time: drag);
        follower.run(follow, FollowParams(target: leader, ms: 0));
        for (final t in [16.0, 32.0, 48.0, 64.0, 80.0]) {
          b.clock.to(t);
          drag.set(t * 2);
        }

        b.clock.to(88);
        Start? captured;
        follower.run(
          captureSpring((s) {
            captured = s;
          }),
          const SpringToParams(to: {'x': 300}),
        );

        expect(captured?.pose['x'], 160);
        expect(captured?.speed['x'], closeTo(2000, 5e-7));
      },
    );

    test('replays a recorded drag and release identically', () {
      final b = bench();
      final recording = record(b.engine);
      final node = Node('dragged');
      final drag = b.engine.value(0);
      final el = b.engine.element(node, rest);
      el.run(trackX, const TrackParams(), time: drag);
      final times = frames(60, 600);
      final actions = <double, void Function()>{
        16: () => drag.set(32),
        32: () => drag.set(64),
        48: () => drag.set(96),
        64: () => drag.set(128),
        80: () => drag.set(160),
        88: () => el.run(springTo, const SpringToParams(to: {'x': 300})),
      };
      drive(b.clock, times, actions);
      recording.stop();

      final clock = ManualClock(0);
      final writer = CollectingWriter<Node>(clock);
      replay(recording.calls, clock: clock, writer: writer, times: times);

      expect(writer.poseAt(node, 110)?['x'], greaterThan(180));
      expect(writesOf(writer), equals(writesOf(b.writer)));
    });
  });
}
