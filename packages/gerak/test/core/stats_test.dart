import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

void main() {
  group('EngineStats', () {
    test('supports equality, hashCode and toString', () {
      const a = EngineStats(
        awakeElements: 2,
        totalElements: 3,
        activeRuns: 1,
        writesLastTick: 2,
        tickCount: 5,
        lastTickAt: 80,
      );
      const b = EngineStats(
        awakeElements: 2,
        totalElements: 3,
        activeRuns: 1,
        writesLastTick: 2,
        tickCount: 5,
        lastTickAt: 80,
      );
      const c = EngineStats(
        awakeElements: 0,
        totalElements: 3,
        activeRuns: 0,
        writesLastTick: 0,
        tickCount: 6,
        lastTickAt: 96,
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
      expect(a.toString(), contains('EngineStats'));
    });

    test('tracks awakeElements, totalElements, activeRuns, writesLastTick, tickCount and lastTickAt', () {
      final b = bench();

      final initial = b.engine.stats();
      expect(
        initial,
        equals(
          const EngineStats(
            awakeElements: 0,
            totalElements: 0,
            activeRuns: 0,
            writesLastTick: 0,
            tickCount: 0,
            lastTickAt: 0,
          ),
        ),
      );

      final el1 = b.engine.element(Node('a'), {'x': 0});
      final el2 = b.engine.element(Node('b'), {'x': 0});
      el1.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 100));
      // Future waiting run on el2.
      el2.run(easeTo, const EaseToParams(to: {'x': 50}, ms: 100), at: 50);

      final beforeTick = b.engine.stats();
      expect(beforeTick.totalElements, equals(2));
      expect(beforeTick.awakeElements, equals(2));
      expect(beforeTick.activeRuns, equals(2));
      expect(beforeTick.tickCount, equals(0));
      expect(beforeTick.writesLastTick, equals(0));

      b.clock.to(20);
      final at20 = b.engine.stats();
      expect(at20.totalElements, equals(2));
      expect(at20.awakeElements, equals(2));
      expect(at20.activeRuns, equals(2));
      expect(at20.writesLastTick, equals(1)); // only el1 moved at t=20
      expect(at20.tickCount, equals(1));
      expect(at20.lastTickAt, equals(20));

      b.clock.to(80);
      final at80 = b.engine.stats();
      expect(at80.writesLastTick, equals(2)); // both el1 and el2 moved
      expect(at80.tickCount, equals(2));
      expect(at80.lastTickAt, equals(80));

      // Advance past both runs so both elements settle and go to sleep at t=160.
      b.clock.to(160);
      expect(b.clock.pending(), isFalse);
      final settled = b.engine.stats();
      expect(settled.totalElements, equals(2));
      expect(settled.awakeElements, equals(0));
      expect(settled.activeRuns, equals(0));
      expect(settled.tickCount, equals(3));
      expect(settled.lastTickAt, equals(160));

      // Direct draw when everything is asleep writes 0 elements.
      b.clock.set(200);
      b.engine.draw();
      final afterNoopDraw = b.engine.stats();
      expect(afterNoopDraw.writesLastTick, equals(0));
      expect(afterNoopDraw.tickCount, equals(settled.tickCount + 1));
      expect(afterNoopDraw.lastTickAt, equals(200));

      el2.remove();
      b.clock.to(216);
      expect(b.engine.stats().totalElements, equals(1));
    });
  });

  group('Engine.debugFrozen', () {
    test('pauses ticks and direct draw, then catches up on pending tick when unfrozen', () {
      final b = bench();
      final InspectableEngine inspectable = b.engine;
      final el = b.engine.element(Node('card'), {'x': 0});
      el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));

      b.clock.to(50);
      final writesBeforeFreeze = b.writer.writes.length;
      final ticksBeforeFreeze = inspectable.stats().tickCount;
      expect(ticksBeforeFreeze, equals(1));

      inspectable.debugFrozen = true;
      expect(inspectable.debugFrozen, isTrue);

      // Scheduled tick arrives while frozen: suppressed, no writes, no tick increment.
      b.clock.to(100);
      expect(b.writer.writes.length, equals(writesBeforeFreeze));
      expect(inspectable.stats().tickCount, equals(ticksBeforeFreeze));

      // Explicit draw() while frozen is also suppressed.
      b.engine.draw();
      expect(b.writer.writes.length, equals(writesBeforeFreeze));
      expect(inspectable.stats().tickCount, equals(ticksBeforeFreeze));

      // Unfreezing re-schedules because a tick was pending while frozen.
      inspectable.debugFrozen = false;
      expect(inspectable.debugFrozen, isFalse);
      expect(b.clock.pending(), isTrue);

      b.clock.to(120);
      expect(inspectable.stats().tickCount, equals(ticksBeforeFreeze + 1));
      expect(inspectable.stats().lastTickAt, equals(120));
      expect(b.writer.writes.length, greaterThan(writesBeforeFreeze));
    });

    test('unfreezing resumes pending cues without dropping them', () {
      final b = bench();
      final cues = <CueEvent>[];
      b.engine.onCue(cues.add);
      b.engine.cue('frozen-cue', at: 50);

      b.engine.debugFrozen = true;
      b.clock.to(60);
      expect(cues, isEmpty);

      b.engine.debugFrozen = false;
      expect(b.clock.pending(), isTrue);
      b.clock.to(80);
      expect(cues, equals([const TimedCue(at: 80, name: 'frozen-cue')]));
    });

    test('unfreezing when idle or disposed does not schedule work', () {
      final b = bench();
      b.engine.debugFrozen = true;
      b.engine.debugFrozen = false;
      expect(b.clock.pending(), isFalse);

      b.engine.cue('x', at: 50);
      b.engine.debugFrozen = true;
      b.clock.to(60);
      b.engine.dispose();
      b.engine.debugFrozen = false;
      expect(b.clock.pending(), isFalse);
    });
  });
}
