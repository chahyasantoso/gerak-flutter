import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

const Pose rest = {'x': 0, 'rotate': 0};

List<Object> fields(RunInfo run) => [run.lane, run.move, run.at, run.state];

void main() {
  group('E94: element.runs() lists the runs an element holds', () {
    test(
      "gives each run's lane, move name, at and state at the clock's now",
      () {
        final b = bench();
        final el = b.engine.element(Node('card'), rest);
        el.lane('tap', mode: LaneMode.add);
        el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));
        el.run(
          kick,
          const KickParams(speed: {'rotate': 90}),
          lane: 'tap',
          at: 500,
        );
        final nudge = el.run(
          Move<Object?>((t, _, _, _) => t > 1000 ? null : {'y': t / 100}),
          null,
          lane: 'nudge',
        );

        drive(b.clock, everyMs(0, 100));
        expect(
          el.runs().map(fields).toList(),
          equals([
            ['main', 'easeTo', 0, RunStatus.running],
            ['tap', 'kick', 500, RunStatus.waiting],
            ['nudge', 'anonymous', 0, RunStatus.running],
          ]),
        );

        nudge.stop();
        drive(b.clock, everyMs(101, 600));
        expect(
          el.runs().map(fields).toList(),
          equals([
            ['main', 'easeTo', 0, RunStatus.ended],
            ['tap', 'kick', 500, RunStatus.running],
            ['nudge', 'anonymous', 0, RunStatus.stopped],
          ]),
        );
      },
    );

    test(
      'marks a run on a value ended at the set that makes its move return null',
      () {
        final b = bench();
        final el = b.engine.element(Node('bar'), rest);
        final scroll = b.engine.value(0);
        el.run(
          Move<Object?>((s, _, _, _) => s > 10 ? null : {'x': s}),
          null,
          time: scroll,
        );
        drive(b.clock, everyMs(0, 20));
        expect(
          el.runs().map((run) => run.state).toList(),
          equals([RunStatus.running]),
        );

        scroll.set(20);
        drive(b.clock, everyMs(21, 40));
        expect(
          el.runs().map((run) => run.state).toList(),
          equals([RunStatus.ended]),
        );
      },
    );

    test('changes no frame when read on every tick', () {
      List<Object> play(bool reading) {
        final b = bench();
        final node = Node('card');
        final el = b.engine.element(node, rest);
        el.lane('tap', mode: LaneMode.add);
        final script = <double, void Function()>{
          0: () => el.run(springTo, const SpringToParams(to: {'x': 120})),
          40: () => el.run(
            kick,
            const KickParams(speed: {'rotate': 200}),
            lane: 'tap',
            at: 90,
          ),
          150: () => el.run(springTo, const SpringToParams(to: {'x': 30})),
        };
        if (reading) {
          for (final time in everyMs(1, 900)) {
            final call = script[time];
            script[time] = () {
              el.runs();
              call?.call();
              el.runs();
            };
          }
        }
        drive(b.clock, everyMs(0, 900), script);
        return [
          for (final w in b.writer.writes) [w.time, w.node.name, w.pose],
        ];
      }

      expect(play(true), equals(play(false)));
    });
  });
}
