import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

final class Rig {
  final ManualClock clock;
  final CollectingWriter<String> writer;
  final Engine<String> engine;
  Rig._(this.clock, this.writer, this.engine);
}

Rig rig() {
  final clock = ManualClock(0);
  final writer = CollectingWriter<String>(clock);
  return Rig._(clock, writer, createEngine(clock: clock, writer: writer));
}

Matcher rangeErrorStarting(String prefix) => throwsA(
  isA<RangeError>().having((e) => e.message, 'message', startsWith(prefix)),
);

void main() {
  group('E81: engine.derive', () {
    test("computes its pose from its inputs' poses in the same tick across clock and value runs", () {
      final Rig(:clock, :writer, :engine) = rig();
      final a = engine.element('a', const {'x': 10, 'y': 0});
      final b = engine.element('b', const {'x': 20, 'y': 5});
      final v = engine.value(0);
      a.run(easeTo, const EaseToParams(to: {'x': 110}, ms: 200));
      b.run(
        scrub(easeTo, ms: 100),
        const EaseToParams(to: {'y': 55}, ms: 100),
        time: v,
      );
      final mid = engine.derive('mid', [a, b], (p) {
        final pa = p[0];
        final pb = p[1];
        return {
          'x': ((pa['x'] ?? 0) + (pb['x'] ?? 0)) / 2,
          'y': (pa['y'] ?? 0) + (pb['y'] ?? 0),
        };
      });

      expect(mid.node, 'mid');
      v.set(50);
      clock.to(100);

      final pa = writer.poseAt('a', 100);
      final pb = writer.poseAt('b', 100);
      final pm = writer.poseAt('mid', 100);
      expect(pa, isNotNull);
      expect(pb, isNotNull);
      expect(
        pm,
        equals({
          'x': ((pa?['x'] ?? 0) + (pb?['x'] ?? 0)) / 2,
          'y': (pa?['y'] ?? 0) + (pb?['y'] ?? 0),
        }),
      );

      v.set(100);
      clock.to(200);
      expect(writer.poseAt('mid', 200), equals({'x': 65, 'y': 55}));
    });

    test('relearns when an input gets a new run mid-flight', () {
      final Rig(:clock, :writer, :engine) = rig();
      final a = engine.element('a', const {'x': 0});
      engine.derive('d', [a], (p) => {'x': (p[0]['x'] ?? 0) * 2});
      a.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));

      clock.to(100);
      a.run(easeTo, const EaseToParams(to: {'x': 300}, ms: 200));
      clock.to(300);

      expect(writer.poseAt('a', 300), equals({'x': 300}));
      expect(writer.poseAt('d', 300), equals({'x': 600}));
    });

    test("sets its rest pose to fn of its inputs' rest poses", () {
      final Rig(:writer, :engine) = rig();
      final a = engine.element('a', const {'x': 12, 'y': 4});
      final b = engine.element('b', const {'x': 8, 'y': 6});
      engine.derive(
        'sum',
        [a, b],
        (p) => {
          'x': (p[0]['x'] ?? 0) + (p[1]['x'] ?? 0),
          'y': (p[0]['y'] ?? 0) + (p[1]['y'] ?? 0),
        },
      );

      expect(writer.poseAt('sum', 0), equals({'x': 20, 'y': 10}));
    });

    test(
      'throws a RangeError for empty inputs or an input from another engine',
      () {
        final Rig(:clock, :engine) = rig();
        final other = createEngine(
          clock: clock,
          writer: CollectingWriter<String>(clock),
        );
        final foreign = other.element('foreign', const {'x': 0});

        expect(
          () => engine.derive('empty', [], (_) => {'x': 0}),
          throwsRangeError,
        );
        expect(
          () => engine.derive('empty', [], (_) => {'x': 0}),
          rangeErrorStarting('gerak: derive'),
        );
        expect(
          () => engine.derive('bad', [foreign], (p) => {'x': p[0]['x'] ?? 0}),
          throwsRangeError,
        );
        expect(
          () => engine.derive('bad', [foreign], (p) => {'x': p[0]['x'] ?? 0}),
          rangeErrorStarting('gerak: derive'),
        );
      },
    );

    test('throws the loop error when an input follows the derived element', () {
      final Rig(:clock, :engine) = rig();
      final a = engine.element('a', const {'x': 0, 'y': 0});
      final d = engine.derive('d', [
        a,
      ], (p) => {'x': (p[0]['x'] ?? 0) + 10, 'y': p[0]['y'] ?? 0});

      expect(
        () {
          a.run(follow, FollowParams(target: d, ms: 100));
          clock.to(16);
        },
        throwsA(
          isA<Error>().having(
            (e) => e.toString(),
            'message',
            contains('follows itself through a loop'),
          ),
        ),
      );
    });

    // Skipped: "gives the same derived poses across timeline seek forward, back, and forward as
    // straight play" uses createTimeline, which the Dart port does not have.

    test('gives the same derived poses under record and replay', () {
      final Rig(:clock, :writer, :engine) = rig();
      final rec = record(engine);
      final a = engine.element('a', const {'x': 0});
      final b = engine.element('b', const {'y': 0});
      engine.derive('d', [
        a,
        b,
      ], (p) => {'x': (p[0]['x'] ?? 0) + 10, 'y': (p[1]['y'] ?? 0) * 2});
      a.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));
      b.run(easeTo, const EaseToParams(to: {'y': 50}, ms: 200));
      final times = [0.0, 50.0, 100.0, 150.0, 200.0];
      for (final t in times) {
        clock.to(t);
      }
      rec.stop();

      final replayClock = ManualClock(0);
      final replayWriter = CollectingWriter<String>(replayClock);
      replay(rec.calls, clock: replayClock, writer: replayWriter, times: times);

      for (final t in times) {
        expect(replayWriter.poseAt('d', t), equals(writer.poseAt('d', t)));
      }
    });

    test('lets a replace lane above main take only the keys it writes', () {
      final Rig(:clock, :writer, :engine) = rig();
      final a = engine.element('a', const {'x': 0, 'y': 0});
      a.run(easeTo, const EaseToParams(to: {'x': 100, 'y': 50}, ms: 200));
      final d = engine.derive('d', [
        a,
      ], (p) => {'x': (p[0]['x'] ?? 0) + 10, 'y': (p[0]['y'] ?? 0) + 20});
      d.lane('override', mode: LaneMode.replace, order: 2);
      d.run(
        easeTo,
        const EaseToParams(to: {'y': 999}, ms: 200),
        lane: 'override',
      );

      clock.to(200);
      expect(writer.poseAt('d', 200), equals({'x': 110, 'y': 999}));
    });

    test('cuts every element derived from a cut element, transitively, in the same frame', () {
      final Rig(:clock, :writer, :engine) = rig();
      final a = engine.element('a', const {'x': 0});
      final other = engine.element('other', const {'x': 0});
      engine.derive('d', [
        a,
        other,
      ], (p) => {'x': (p[0]['x'] ?? 0) + (p[1]['x'] ?? 0)});
      final d = engine.derive('dd', [other], (p) => {'x': p[0]['x'] ?? 0});
      engine.derive('ddd', [d], (p) => {'x': p[0]['x'] ?? 0});
      clock.to(16);
      other.cut();
      clock.to(32);
      expect(
        writer.cuts.map((cut) => cut.node).toList()..sort(),
        equals(['d', 'dd', 'ddd', 'other']),
      );
      a.cut();
      clock.to(48);
      expect(
        writer.cuts.skip(4).map((cut) => cut.node).toList()..sort(),
        equals(['a', 'd']),
      );
    });

    test('cuts an element derived from one a jumping value cuts', () {
      final Rig(:clock, :writer, :engine) = rig();
      final v = engine.value(0);
      final a = engine.element('a', const {'x': 0});
      a.run(
        scrub(easeTo, ms: 100),
        const EaseToParams(to: {'x': 100}, ms: 100),
        time: v,
      );
      engine.derive('d', [a], (p) => {'x': p[0]['x'] ?? 0});
      clock.to(16);
      v.set(100, jump: true);
      clock.to(32);
      expect(
        writer.cuts.map((cut) => cut.node).toList()..sort(),
        equals(['a', 'd']),
      );
    });
  });
}
