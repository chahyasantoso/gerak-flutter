import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

String kindOf<N>(Call<N> call) => switch (call) {
  ElementCall() => 'element',
  LaneCall() => 'lane',
  ReleaseCall() => 'release',
  RunCall() => 'run',
  ChangeCall() => 'change',
  StopCall() => 'stop',
  CutCall() => 'cut',
  RemoveCall() => 'remove',
  StayCall() => 'stay',
  ValueCall() => 'value',
  SmoothCall() => 'smooth',
  SetCall() => 'set',
  FlingCall() => 'fling',
  PausableTimeCall() => 'pausable time',
  PauseCall() => 'pause',
  RateCall() => 'rate',
  RewindCall() => 'rewind',
  ResumeCall() => 'resume',
  PolicyCall() => 'policy',
  CueCall() => 'cue',
};

void main() {
  group(
    'onCall: the engine emits every call once, stamped with its clock time',
    () {
      test('emits each call with its ids, its time and `at` as given', () {
        final b = bench();
        final calls = <Call<Node>>[];
        final stop = b.engine.onCall(calls.add);
        final node = Node('card');
        b.clock.to(5);
        final v = b.engine.value(2);
        final el = b.engine.element(node, {'x': 0});
        el.lane('walk', mode: LaneMode.replace, order: 1, weightBy: v);
        b.clock.to(9);
        final run = el.run(
          glide,
          const GlideParams({'x': 10}),
          lane: 'walk',
          at: 3,
        );
        run.change(const GlideParams({'x': 20}));
        v.set(0.5);
        el.release('walk', ms: 50);
        run.stop();
        el.removeWith(fade, 10.0);
        stop();
        el.run(hold, const <String, double>{'x': 1});

        expect(
          [
            for (final call in calls) [kindOf(call), call.time],
          ],
          equals([
            ['value', 5],
            ['element', 5],
            ['lane', 5],
            ['run', 9],
            ['change', 9],
            ['set', 9],
            ['release', 9],
            ['stop', 9],
            ['remove', 9],
          ]),
        );
        final value = calls[0] as ValueCall<Node>;
        final element = calls[1] as ElementCall<Node>;
        final lane = calls[2] as LaneCall<Node>;
        final started = calls[3] as RunCall<Node>;
        final changed = calls[4] as ChangeCall<Node>;
        expect(value.initial, equals(2));
        expect(identical(element.node, node), isTrue);
        expect(element.rest, equals({'x': 0}));
        expect(lane.element, equals(element.element));
        expect(
          lane.weight,
          isA<ValueWeight>().having((w) => w.value, 'value', value.value),
        );
        expect(started.lane, equals('walk'));
        expect(started.at, equals(3));
        expect(started.value, isNull);
        expect(changed.run, equals(started.run));
        expect(
          changed.params,
          isA<GlideParams>().having((p) => p.to, 'to', equals({'x': 20})),
        );
      });

      test('hands a replayer the move and params a run was made with', () {
        final b = bench();
        final calls = <Call<Node>>[];
        b.engine.onCall(calls.add);
        const params = GlideParams({'x': 10});
        b.engine.element(Node('card'), {'x': 0}).run(glide, params);
        final started = calls.whereType<RunCall<Node>>().firstOrNull;

        expect(started, isNotNull);
        final given = started!.bound<List<Object?>>(
          <P>(Move<P> move, P given) => [move, given],
        );
        expect(identical(given[0], glide), isTrue);
        expect(identical(given[1], params), isTrue);
      });

      test('emits release `at` as null when omitted and as the given number when provided', () {
        final b = bench();
        final calls = <Call<Node>>[];
        b.engine.onCall(calls.add);
        final el = b.engine.element(Node('card'), {'x': 0});
        el.lane('walk', mode: LaneMode.replace, order: 1);
        el.release('walk', ms: 50);
        el.release('walk', ms: 80, at: 12);

        final releases = calls.whereType<ReleaseCall<Node>>().toList();
        expect(releases, hasLength(2));
        expect([
          releases[0].name,
          releases[0].ms,
          releases[0].at,
        ], equals(['walk', 50, null]));
        expect([
          releases[1].name,
          releases[1].ms,
          releases[1].at,
        ], equals(['walk', 80, 12]));
      });

      test('records ValueCall bounds and FlingCall parameters', () {
        final b = bench();
        final calls = <Call<Node>>[];
        b.engine.onCall(calls.add);
        b.clock.to(10);
        final v = b.engine.value(5, min: 0, max: 100, give: 40);
        b.clock.to(20);
        v.flingTo(points: [0, 50, 100], speed: 400, rate: 0.99);

        expect(
          [
            for (final c in calls) [kindOf(c), c.time],
          ],
          equals([
            ['value', 10],
            ['fling', 20],
          ]),
        );
        final vc = calls[0] as ValueCall<Node>;
        expect(vc.initial, equals(5));
        expect(vc.min, equals(0));
        expect(vc.max, equals(100));
        expect(vc.give, equals(40));

        final fc = calls[1] as FlingCall<Node>;
        expect(fc.value, equals(vc.value));
        expect(fc.points, equals([0, 50, 100]));
        expect(fc.speed, equals(400));
        expect(fc.rate, equals(0.99));
        expect(fc.snap, isNull);
        expect(fc.spring, isNull);
      });

      test('records CueCall with name, optional at and bound run id', () {
        final b = bench();
        final calls = <Call<Node>>[];
        b.engine.onCall(calls.add);
        b.clock.to(5);
        final el = b.engine.element(Node('card'), {'x': 0});
        final run = el.run(glide, const GlideParams({'x': 10}));
        b.clock.to(12);
        b.engine.cue('immediate');
        b.engine.cue('scheduled', at: 50);
        b.engine.cue('bound', at: 80, run: run);

        final runCall = calls.whereType<RunCall<Node>>().single;
        final cueCalls = calls.whereType<CueCall<Node>>().toList();
        expect(cueCalls, hasLength(3));
        expect(
          [for (final c in cueCalls) (kindOf(c), c.time, c.name, c.at, c.run)],
          equals([
            ('cue', 12.0, 'immediate', null, null),
            ('cue', 12.0, 'scheduled', 50.0, null),
            ('cue', 12.0, 'bound', 80.0, runCall.run),
          ]),
        );
      });
    },
  );
}
