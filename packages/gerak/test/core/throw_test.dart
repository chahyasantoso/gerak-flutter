import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

const Pose rest = {'x': 0, 'y': 0};

/// A throw whose message holds [text], as vitest's `toThrow(text)`.
Matcher throwsWith(String text) => throwsA(
  predicate((Object? e) => e.toString().contains(text), 'error with "$text"'),
);

final class _ArmingWriter extends Writer<Node> {
  final void Function(Pose pose) onWrite;
  _ArmingWriter(this.onWrite);

  @override
  void write(Node node, Pose pose) => onWrite(pose);

  @override
  void detach(Node node, {bool keep = false}) {}
}

/// easeTo that throws once its run is past 400: a move that fails mid-run.
final _failsLate = Move<EaseToParams>((t, start, params, world) {
  if (t > 400) throw RangeError('fails after 400');
  return easeTo(t, start, params, world);
}, name: 'failsLate');

void main() {
  group('E23: a throwing move in a tick or value.set drops only its run and keeps the engine alive', () {
    test(
      'drops a move that throws while another element keeps moving and flushes',
      () {
        final b = bench();
        final bad = Node('bad-loop');
        final good = Node('good-spring');
        final badEl = b.engine.element(bad, rest);
        final goodEl = b.engine.element(good, rest);

        badEl.run(_failsLate, const EaseToParams(to: {'x': 100}, ms: 500));
        goodEl.run(springTo, const SpringToParams(to: {'x': 100}));

        b.clock.to(400);
        final beforeGood = read(b.writer, good, 'x', 400, rest);
        expect(beforeGood, greaterThan(0));

        // At 450 the move throws.
        expect(() => b.clock.step(50), throwsRangeError);

        // The other element still advanced in that same tick, flush ran, and the loop stayed scheduled.
        final duringGood = read(b.writer, good, 'x', 450, rest);
        expect(duringGood, greaterThan(beforeGood));
        expect(b.writer.flushes, contains(450.0));
        expect(b.clock.pending(), isTrue);

        // Later steps do not throw and the good element continues to settle.
        expect(() => b.clock.step(50), returnsNormally);
        expect(() => b.clock.step(200), returnsNormally);
        expect(
          read(b.writer, good, 'x', 700, rest),
          greaterThanOrEqualTo(duringGood),
        );
        expect(read(b.writer, bad, 'x', 700, rest), equals(0));
      },
    );

    test('drops a scrubbed move that throws under value.set, keeps the new value, and lets later ticks run', () {
      final b = bench();
      final node = Node('bad-scrub');
      final v = b.engine.value(0);
      final el = b.engine.element(node, rest);

      el.run(
        scrub(easeTo, ms: 200),
        const EaseToParams(to: {'x': 100}, ms: 100),
        time: v,
      );
      b.clock.step(16);
      expect(read(b.writer, node, 'x', 16, rest), equals(0));

      // Setting v to 150 makes easeTo (ms 100) return null inside [0, 200], so scrub throws.
      expect(() => v.set(150), throwsRangeError);
      expect(v.current, equals(150));

      expect(() => b.clock.step(16), returnsNormally);
      expect(() => v.set(180), returnsNormally);
      expect(() => b.clock.step(16), returnsNormally);
      expect(read(b.writer, node, 'x', 48, rest), equals(0));
    });

    test('blames a throwing leader rather than its follower, so the follower stays alive', () {
      final b = bench();
      final leaderNode = Node('leader');
      final followerNode = Node('follower');
      final leader = b.engine.element(leaderNode, rest);
      final follower = b.engine.element(followerNode, rest);

      final throwsLater = Move<Object?>((t, _, _, _) {
        if (t >= 100) throw StateError('leader failed');
        return {'x': t};
      });

      leader.run(throwsLater, null);
      follower.run(
        follow,
        FollowParams(target: leader, offset: const {'x': 10}, ms: 50),
      );

      b.clock.to(50);
      expect(read(b.writer, leaderNode, 'x', 50, rest), equals(50));
      expect(read(b.writer, followerNode, 'x', 50, rest), closeTo(60, 0.05));

      expect(() => b.clock.to(100), throwsWith('leader failed'));

      // Leader's run was dropped (back to rest 0), follower is still alive and tracks leader.
      expect(() => b.clock.to(150), returnsNormally);
      expect(read(b.writer, leaderNode, 'x', 150, rest), equals(0));
      expect(read(b.writer, followerNode, 'x', 150, rest), closeTo(10, 0.05));

      // Moving the leader again proves the follower's run was not dropped.
      leader.run(easeTo, const EaseToParams(to: {'x': 40}, ms: 50));
      expect(() => b.clock.to(200), returnsNormally);
      expect(read(b.writer, leaderNode, 'x', 200, rest), equals(40));
      expect(read(b.writer, followerNode, 'x', 200, rest), closeTo(50, 0.05));
    });

    test('makes change and stop no-ops on a dropped run', () {
      final b = bench();
      final node = Node('dropped-handle');
      final el = b.engine.element(node, rest);

      final handle = el.run(
        _failsLate,
        const EaseToParams(to: {'x': 100}, ms: 500),
      );
      b.clock.to(400);
      expect(() => b.clock.step(50), throwsRangeError);

      expect(
        () => handle.change(const EaseToParams(to: {'x': 50}, ms: 500)),
        returnsNormally,
      );
      expect(() => handle.stop(), returnsNormally);
      expect(() => b.clock.step(50), returnsNormally);
      expect(read(b.writer, node, 'x', 500, rest), equals(0));
    });

    test('draws again an element whose run was dropped after it was written in the same tick', () {
      final b = bench();
      final leaderNode = Node('written-first');
      final readerNode = Node('reads-the-past');
      final leader = b.engine.element(leaderNode, rest);
      final reader = b.engine.element(readerNode, rest);

      var armed = false;
      final failsWhenArmed = Move<Object?>((t, _, _, _) {
        if (armed) throw StateError('leader failed');
        return {'x': t};
      });
      final armsThenReads = Move<Identified>((t, start, target, world) {
        if (t < 80) return {'y': 0};
        armed = true;
        world.poseOf(target, start.at + t);
        return null;
      });

      final v = b.engine.value(50);
      leader.run(failsWhenArmed, null, time: v);
      reader.run<Identified>(armsThenReads, leader, at: 20);
      b.clock.to(50);
      expect(() => b.clock.to(100), throwsWith('leader failed'));

      // The idle leader was drawn at x 50 this tick before its run was dropped; the next tick draws its rest.
      expect(read(b.writer, leaderNode, 'x', 100, rest), equals(50));
      expect(b.clock.pending(), isTrue);
      b.clock.step(16);
      expect(read(b.writer, leaderNode, 'x', 116, rest), equals(0));
    });

    test('finishes removing an element whose exit throws after it was composed in the same tick', () {
      final clock = ManualClock(0);
      var armed = false;
      final written = <Pose>[];
      final engine = createEngine<Node>(
        clock: clock,
        writer: _ArmingWriter((pose) {
          written.add(pose);
          armed = true;
        }),
      );
      final el = engine.element(Node('leaving'), rest);
      armed = false;
      final exit = Move<Object?>((t, _, _, _) {
        if (armed && t > 0) throw StateError('exit failed');
        return {'x': t};
      });
      el.removeWith(exit, null);
      // compose writes (which arms the exit), then moving() evaluates the exit and it throws.
      expect(() => clock.to(10), throwsWith('exit failed'));
      expect(() => clock.step(16), returnsNormally);
      expect(clock.pending(), isFalse);
    });
  });
}
