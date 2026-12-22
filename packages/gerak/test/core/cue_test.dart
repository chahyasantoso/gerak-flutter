import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

String describeCue(CueEvent event) => switch (event) {
  TimedCue(:final at, :final name) => 'timed:$name@$at',
  RunCue(:final at, :final name, :final runId, :final move) =>
    'run:$name@$at#$runId($move)',
};

final class _RecordingObserver extends EngineObserver {
  final List<InspectableEngine> created = [];
  final List<InspectableEngine> disposed = [];
  final List<(InspectableEngine, CueEvent)> cues = [];
  final List<(InspectableEngine, double, EngineStats)> ticks = [];

  @override
  void onEngineCreated(InspectableEngine engine) {
    created.add(engine);
  }

  @override
  void onEngineDisposed(InspectableEngine engine) {
    disposed.add(engine);
  }

  @override
  void onCue(InspectableEngine engine, CueEvent event) {
    cues.add((engine, event));
  }

  @override
  void onTick(InspectableEngine engine, double now, EngineStats stats) {
    ticks.add((engine, now, stats));
  }
}

void main() {
  group('CueEvent value semantics', () {
    test('supports exhaustive switching, equality, hashCode and toString', () {
      const a = TimedCue(at: 10, name: 'ping');
      const b = TimedCue(at: 10, name: 'ping');
      const c = TimedCue(at: 20, name: 'ping');
      const r1 = RunCue(at: 50, name: 'landed', runId: 3, move: 'springTo');
      const r2 = RunCue(at: 50, name: 'landed', runId: 3, move: 'springTo');
      const r3 = RunCue(at: 50, name: 'landed', runId: 4, move: 'springTo');

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
      expect(a, isNot(equals(r1)));
      expect(r1, equals(r2));
      expect(r1.hashCode, equals(r2.hashCode));
      expect(r1, isNot(equals(r3)));

      expect(describeCue(a), equals('timed:ping@10.0'));
      expect(describeCue(r1), equals('run:landed@50.0#3(springTo)'));
      expect(a.toString(), contains('TimedCue'));
      expect(r1.toString(), contains('RunCue'));
    });
  });

  group('Engine.cue and Engine.onCue', () {
    test('fires immediate cues on the next tick as TimedCue', () {
      final b = bench();
      final events = <CueEvent>[];
      b.engine.onCue(events.add);

      b.engine.cue('pop');
      expect(events, isEmpty);
      expect(b.clock.pending(), isTrue);

      b.clock.to(16);
      expect(events, equals([const TimedCue(at: 16, name: 'pop')]));
      expect(b.clock.pending(), isFalse);
    });

    test('keeps ticking until scheduled cues fire at or after their time', () {
      final b = bench();
      final events = <CueEvent>[];
      b.engine.onCue(events.add);

      b.engine.cue('later', at: 100);
      b.clock.to(50);
      expect(events, isEmpty);
      expect(b.clock.pending(), isTrue);

      b.clock.to(99);
      expect(events, isEmpty);
      expect(b.clock.pending(), isTrue);

      b.clock.to(104);
      expect(events, equals([const TimedCue(at: 104, name: 'later')]));
      expect(b.clock.pending(), isFalse);
    });

    test('cancel handle prevents a pending cue from firing', () {
      final b = bench();
      final events = <CueEvent>[];
      b.engine.onCue(events.add);

      final cancel = b.engine.cue('ghost', at: 50);
      b.clock.to(20);
      cancel();
      b.clock.to(60);

      expect(events, isEmpty);
    });

    test('onCue unsubscribe stops delivering events to that listener', () {
      final b = bench();
      final events = <CueEvent>[];
      final off = b.engine.onCue(events.add);

      b.engine.cue('first');
      b.clock.to(16);
      off();
      b.engine.cue('second');
      b.clock.to(32);

      expect(events, equals([const TimedCue(at: 16, name: 'first')]));
    });

    test('run-bound cue defaults to run.lands and fires RunCue', () {
      final b = bench();
      final events = <CueEvent>[];
      b.engine.onCue(events.add);
      final el = b.engine.element(Node('card'), {'x': 0});
      final run = el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));
      expect(run.lands, equals(200));

      b.engine.cue('arrived', run: run);
      b.clock.to(150);
      expect(events, isEmpty);

      b.clock.to(200);
      expect(events, hasLength(1));
      final event = events.single;
      expect(event, isA<RunCue>());
      final runCue = event as RunCue;
      expect(runCue.name, equals('arrived'));
      expect(runCue.at, equals(200));
      expect(runCue.move, equals('easeTo'));
    });

    test('run-bound cue with explicit at fires at that time', () {
      final b = bench();
      final events = <CueEvent>[];
      b.engine.onCue(events.add);
      final el = b.engine.element(Node('card'), {'x': 0});
      final run = el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));

      b.engine.cue('midpoint', at: 100, run: run);
      b.clock.to(90);
      expect(events, isEmpty);

      b.clock.to(100);
      expect(events, hasLength(1));
      expect(
        events.single,
        isA<RunCue>()
            .having((e) => e.name, 'name', 'midpoint')
            .having((e) => e.at, 'at', 100.0)
            .having((e) => e.move, 'move', 'easeTo'),
      );
    });

    test('run-bound cue auto-cancels when run is stopped', () {
      final b = bench();
      final events = <CueEvent>[];
      b.engine.onCue(events.add);
      final el = b.engine.element(Node('card'), {'x': 0});
      final run = el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));

      b.engine.cue('arrived', run: run);
      b.clock.to(50);
      run.stop();
      b.clock.to(250);

      expect(events, isEmpty);
    });

    test('run-bound cue auto-cancels when waiting run is stopped', () {
      final b = bench();
      final events = <CueEvent>[];
      b.engine.onCue(events.add);
      final el = b.engine.element(Node('card'), {'x': 0});
      final run = el.run(
        easeTo,
        const EaseToParams(to: {'x': 100}, ms: 200),
        at: 50,
      );

      b.engine.cue('arrived', at: 250, run: run);
      b.clock.to(20);
      run.stop();
      b.clock.to(300);

      expect(events, isEmpty);
    });

    test(
      'run-bound cue auto-cancels on overlapping interruption in same lane',
      () {
        final b = bench();
        final events = <CueEvent>[];
        b.engine.onCue(events.add);
        final el = b.engine.element(Node('card'), {'x': 0, 'y': 0});
        final first = el.run(
          easeTo,
          const EaseToParams(to: {'x': 100}, ms: 200),
        );

        b.engine.cue('first-done', run: first);
        b.clock.to(60);
        el.run(easeTo, const EaseToParams(to: {'x': 0}, ms: 200));
        b.clock.to(220);

        expect(events, isEmpty);
      },
    );

    test(
      'run-bound cue is NOT cancelled by non-overlapping property or lane',
      () {
        final b = bench();
        final events = <CueEvent>[];
        b.engine.onCue(events.add);
        final el = b.engine.element(Node('card'), {'x': 0, 'y': 0});
        el.lane('fx', mode: LaneMode.add, order: 1);
        final xRun = el.run(
          easeTo,
          const EaseToParams(to: {'x': 100}, ms: 200),
        );

        b.engine.cue('x-done', run: xRun);
        b.clock.to(50);
        // Disjoint property on same lane.
        el.run(easeTo, const EaseToParams(to: {'y': 50}, ms: 200));
        // Same property on a different lane.
        el.run(easeTo, const EaseToParams(to: {'x': 10}, ms: 200), lane: 'fx');
        b.clock.to(200);

        expect(events, hasLength(1));
        expect(events.single.name, equals('x-done'));
      },
    );

    test(
      'run-bound cue auto-cancels when element is removed before cue fires',
      () {
        final b = bench();
        final events = <CueEvent>[];
        b.engine.onCue(events.add);
        final el = b.engine.element(Node('card'), {'x': 0});
        final run = el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));

        b.engine.cue('arrived', run: run);
        b.clock.to(50);
        el.remove();
        b.clock.to(250);

        expect(events, isEmpty);
      },
    );

    test('returns no-op when binding cue to an already ended, stopped, or removed run', () {
      final b = bench();
      final events = <CueEvent>[];
      b.engine.onCue(events.add);

      final el1 = b.engine.element(Node('ended'), {'x': 0});
      final endedRun = el1.run(
        easeTo,
        const EaseToParams(to: {'x': 10}, ms: 50),
      );
      b.clock.to(100);

      final el2 = b.engine.element(Node('stopped'), {'x': 0});
      final stoppedRun = el2.run(
        easeTo,
        const EaseToParams(to: {'x': 10}, ms: 200),
      );
      stoppedRun.stop();

      final el3 = b.engine.element(Node('removed'), {'x': 0});
      final removedRun = el3.run(
        easeTo,
        const EaseToParams(to: {'x': 10}, ms: 200),
      );
      el3.remove();
      b.clock.to(116);

      b.engine.cue('after-end', at: 150, run: endedRun);
      b.engine.cue('after-stop', at: 150, run: stoppedRun);
      b.engine.cue('after-remove', at: 150, run: removedRun);
      b.clock.to(200);

      expect(events, isEmpty);
    });

    test('validates name, finite at, and foreign run handles', () {
      final b1 = bench();
      final b2 = bench();
      final el2 = b2.engine.element(Node('other'), {'x': 0});
      final foreignRun = el2.run(glide, const GlideParams({'x': 10}));

      expect(() => b1.engine.cue(''), throwsArgumentError);
      expect(() => b1.engine.cue('nan', at: double.nan), throwsRangeError);
      expect(() => b1.engine.cue('inf', at: double.infinity), throwsRangeError);
      expect(
        () => b1.engine.cue('ninf', at: double.negativeInfinity),
        throwsRangeError,
      );
      expect(
        () => b1.engine.cue('foreign', run: foreignRun),
        throwsArgumentError,
      );
    });

    test(
      'isolates throwing cue listeners and removes the throwing listener',
      () {
        final b = bench();
        final seen = <String>[];
        var badCalls = 0;

        b.engine.onCue((event) {
          badCalls += 1;
          throw StateError('listener boom');
        });
        b.engine.onCue((event) => seen.add(event.name));

        b.engine.cue('first');
        expect(() => b.clock.to(16), throwsStateError);
        expect(badCalls, equals(1));
        expect(seen, equals(['first']));

        b.engine.cue('second');
        b.clock.to(32);
        expect(badCalls, equals(1));
        expect(seen, equals(['first', 'second']));
      },
    );

    test('dispose clears pending cues and listeners and makes cue a no-op', () {
      final b = bench();
      final events = <CueEvent>[];
      b.engine.onCue(events.add);
      b.engine.cue('pending', at: 50);

      b.engine.dispose();
      final cancel = b.engine.cue('after-dispose', at: 60);
      cancel();
      b.clock.to(100);

      expect(events, isEmpty);
    });
  });

  group('CueCall replay and EngineObserver.debugObserver', () {
    late _RecordingObserver observer;

    setUp(() {
      observer = _RecordingObserver();
      EngineObserver.debugObserver = observer;
    });

    tearDown(() {
      EngineObserver.debugObserver = null;
    });

    test('notifies debugObserver on create, cue, tick and dispose', () {
      final b = bench();
      expect(observer.created, equals([b.engine]));

      final el = b.engine.element(Node('card'), {'x': 0});
      final run = el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 100));
      b.engine.cue('hit', run: run);

      b.clock.to(50);
      expect(observer.ticks, isNotEmpty);
      expect(observer.ticks.last.$2, equals(50));
      expect(observer.ticks.last.$3.tickCount, equals(1));
      expect(observer.cues, isEmpty);

      b.clock.to(100);
      expect(observer.cues, hasLength(1));
      expect(observer.cues.single.$1, same(b.engine));
      expect(
        observer.cues.single.$2,
        isA<RunCue>()
            .having((e) => e.name, 'name', 'hit')
            .having((e) => e.at, 'at', 100.0)
            .having((e) => e.move, 'move', 'easeTo'),
      );

      b.engine.dispose();
      expect(observer.disposed, equals([b.engine]));
    });

    test('replays recorded CueCalls identically on a fresh engine', () {
      final b = bench();
      final rec = record(b.engine);
      final liveEvents = <CueEvent>[];
      b.engine.onCue(liveEvents.add);

      final el = b.engine.element(Node('card'), {'x': 0});
      final run = el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 120));
      b.engine.cue('timed', at: 50);
      b.engine.cue('landed', run: run);

      final frameTimes = [16.0, 50.0, 100.0, 120.0, 160.0];
      for (final t in frameTimes) {
        b.clock.to(t);
      }
      rec.stop();

      expect(rec.calls.whereType<CueCall<Node>>(), hasLength(2));
      expect(liveEvents, hasLength(2));

      observer.cues.clear();
      final replayClock = ManualClock(0);
      final replayWriter = CollectingWriter<Node>(replayClock);
      replay<Node>(
        rec.calls,
        clock: replayClock,
        writer: replayWriter,
        times: frameTimes,
      );

      final replayedEvents = [for (final (_, event) in observer.cues) event];
      expect(replayedEvents, equals(liveEvents));
    });
  });

  group('a cue at a run landing', () {
    test('follows the landing when the run changes', () {
      final b = bench();
      final fired = <double>[];
      b.engine.onCue((event) => fired.add(event.at));
      final run = b.engine
          .element(Node('card'), {'x': 0})
          .run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));
      b.engine.cue('arrived', run: run);

      b.clock.to(100);
      run.change(const EaseToParams(to: {'x': 100}, ms: 1000));
      b.clock.to(1099);
      expect(fired, isEmpty);

      b.clock.to(1100);
      expect(fired, equals([1100]));
    });

    test('waits for a run that has not started yet', () {
      final b = bench();
      final fired = <double>[];
      b.engine.onCue((event) => fired.add(event.at));
      final run = b.engine
          .element(Node('card'), {'x': 0})
          .run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200), at: 50);
      b.engine.cue('arrived', run: run);

      b.clock.to(16);
      b.clock.to(249);
      expect(fired, isEmpty);

      b.clock.to(250);
      expect(fired, equals([250]));
    });
  });
}
