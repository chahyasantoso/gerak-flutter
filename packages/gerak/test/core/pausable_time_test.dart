import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart'
    show OscillateParams, oscillate, EaseToParams, easeTo, loop, Eases;
import 'package:gerak/tools.dart' show record, replay;
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

const Pose rest = {'x': 0};

void main() {
  group('a pausable time reads the ms it has run', () {
    test('counts from 0 where it is made, holds while paused and goes on from there', () {
      final b = bench();
      b.clock.to(100);
      final time = b.engine.pausableTime();
      expect(time.current, 0);
      expect(time.running, isTrue);
      b.clock.to(300);
      expect(time.current, 200);
      expect(time.speed, 1000);
      time.pause();
      b.clock.to(500);
      expect(time.current, 200);
      expect(time.running, isFalse);
      expect(time.speed, 0);
      time.resume();
      b.clock.to(600);
      expect(time.current, 300);
      expect(time.running, isTrue);
    });

    test('pausing a paused time or resuming a running one changes nothing', () {
      final b = bench();
      final time = b.engine.pausableTime(running: false);
      b.clock.to(100);
      time.pause();
      expect(time.current, 0);
      time.resume();
      b.clock.to(150);
      time.resume();
      b.clock.to(200);
      expect(time.current, 100);
    });

    test('cannot weight a lane', () {
      final b = bench();
      final time = b.engine.pausableTime();
      final element = b.engine.element(Node('weighted'), rest);
      expect(
        () => element.lane('a', mode: LaneMode.add, weightBy: time),
        throwsArgumentError,
      );
    });
  });

  group('a run on a pausable time', () {
    test('holds its pose while the time is paused and goes on from it', () {
      final b = bench();
      final node = Node('held');
      final time = b.engine.pausableTime();
      b.engine.element(node, rest).run(tick, 1.0, time: time);
      drive(b.clock, everyMs(0, 400), {100: time.pause, 300: time.resume});

      expect(read(b.writer, node, 'x', 100, rest), 100);
      expect(read(b.writer, node, 'x', 299, rest), 100);
      expect(read(b.writer, node, 'x', 400, rest), 200);
      expect(largestStep(track(b.writer, node, 'x', everyMs(0, 400), rest)), 1);
    });

    test('lets the frames stop while the time is paused, and starts them as it resumes', () {
      final b = bench();
      final node = Node('asleep');
      final time = b.engine.pausableTime();
      b.engine.element(node, rest).run(tick, 1.0, time: time);
      drive(b.clock, everyMs(0, 100), {100: time.pause});
      drive(b.clock, everyMs(101, 200));
      expect(b.clock.pending(), isFalse);

      time.resume();
      expect(b.clock.pending(), isTrue);
      drive(b.clock, everyMs(201, 250));
      expect(read(b.writer, node, 'x', 250, rest), 150);
    });

    test(
      'plays a loop on from where it stopped, as if the pause had not been',
      () {
        const params = OscillateParams(by: {'x': 10}, ms: 1000, phase: 0.3);
        final b = bench();
        final node = Node('looping');
        final time = b.engine.pausableTime();
        b.engine.element(node, rest).run(oscillate, params, time: time);
        drive(b.clock, everyMs(0, 2600), {337: time.pause, 2000: time.resume});

        final plain = bench();
        final clockNode = Node('on the clock');
        plain.engine.element(clockNode, rest).run(oscillate, params);
        drive(plain.clock, everyMs(0, 1000));

        for (final at in [0.0, 200.0, 337.0]) {
          expect(
            read(b.writer, node, 'x', at, rest),
            closeTo(read(plain.writer, clockNode, 'x', at, rest), 1e-9),
          );
        }
        for (final at in [1000.0, 1999.0]) {
          expect(
            read(b.writer, node, 'x', at, rest),
            closeTo(read(plain.writer, clockNode, 'x', 337, rest), 1e-9),
          );
        }
        for (final ran in [338.0, 500.0, 937.0]) {
          expect(
            read(b.writer, node, 'x', ran + 1663, rest),
            closeTo(read(plain.writer, clockNode, 'x', ran, rest), 1e-9),
          );
        }
      },
    );

    test('counts only the running ms towards its end', () {
      final b = bench();
      final node = Node('slid');
      final time = b.engine.pausableTime();
      final element = b.engine.element(node, rest);
      element.run(slide, const SlideParams({'x': 100}, 200), time: time);
      drive(b.clock, everyMs(0, 700), {100: time.pause, 500: time.resume});

      expect(
        read(b.writer, node, 'x', 499, rest),
        read(b.writer, node, 'x', 100, rest),
      );
      expect(read(b.writer, node, 'x', 599, rest), lessThan(100));
      expect(read(b.writer, node, 'x', 601, rest), 100);
      expect(element.runs().single.state, RunStatus.ended);
      expect(b.clock.pending(), isFalse);
    });

    test('takes a change while paused from where it holds, and moves on as the time resumes', () {
      final b = bench();
      final node = Node('changed');
      final time = b.engine.pausableTime();
      final run = b.engine
          .element(node, rest)
          .run(slide, const SlideParams({'x': 100}, 200), time: time);
      drive(b.clock, everyMs(0, 400), {
        100: time.pause,
        200: () => run.change(const SlideParams({'x': -50}, 200)),
        300: time.resume,
      });

      final held = read(b.writer, node, 'x', 100, rest);
      expect(read(b.writer, node, 'x', 299, rest), held);
      expect(read(b.writer, node, 'x', 400, rest), lessThan(held));
      expect(
        largestStep(track(b.writer, node, 'x', everyMs(0, 400), rest)),
        lessThan(2),
      );
    });

    test('reads right long after it began, through many pauses', () {
      final b = bench();
      final node = Node('long');
      final time = b.engine.pausableTime();
      b.engine.element(node, rest).run(tick, 1.0, time: time);
      final script = <double, void Function()>{
        for (var i = 1; i <= 20; i += 1)
          i * 1000.0: i.isOdd ? time.pause : time.resume,
      };
      drive(b.clock, frames(60, 21000), script);
      b.clock.to(21500);

      // Running from 0 to 1000, 2000 to 3000, and so on to 19000, then from 20000 on: 10 whole
      // seconds and 1500 ms by 21500.
      expect(read(b.writer, node, 'x', 21500, rest), 11500);
      expect(time.current, 11500);
    });

    test('a star turning on a loop holds its turn under the pause', () {
      final b = bench();
      final node = Node('star');
      final time = b.engine.pausableTime();
      b.engine
          .element(node, const {'rotateY': 0})
          .run(
            loop(easeTo, ms: 9000),
            const EaseToParams(
              to: {'rotateY': 360},
              ms: 9000,
              ease: Eases.linear,
            ),
            time: time,
          );
      drive(b.clock, frames(60, 6000), {1500: time.pause, 4500: time.resume});

      const rested = {'rotateY': 0.0};
      expect(read(b.writer, node, 'rotateY', 4500, rested), closeTo(60, 1e-9));
      expect(read(b.writer, node, 'rotateY', 6000, rested), closeTo(120, 1e-9));
    });
  });

  group('watching a pausable time', () {
    test('calls back on each frame it runs, and not while it is paused', () {
      final b = bench();
      final time = b.engine.pausableTime();
      final seen = <double>[];
      b.engine.watch(time, seen.add);
      drive(b.clock, [10, 20, 30, 40, 50], {20: time.pause});
      expect(b.clock.pending(), isFalse);
      expect(seen, equals([10, 20]));
    });

    test(
      'crosses a reading as the time runs past it, not while it is paused',
      () {
        final b = bench();
        final time = b.engine.pausableTime();
        final crossed = <double>[];
        b.engine.cross(time, 250, (_) => crossed.add(b.clock.now()));
        drive(b.clock, frames(100, 600), {200: time.pause, 400: time.resume});
        expect(crossed, equals([450]));
      },
    );
  });

  test('a replay plays the same poses', () {
    final b = bench();
    final recording = record(b.engine);
    final node = Node('replayed');
    final time = b.engine.pausableTime();
    b.engine
        .element(node, rest)
        .run(
          oscillate,
          const OscillateParams(by: {'x': 10}, ms: 700),
          time: time,
        );
    final times = frames(60, 2000);
    drive(b.clock, times, {
      300: time.pause,
      900: time.resume,
      1400: time.pause,
      1500: time.resume,
    });
    recording.stop();

    final clock = ManualClock(0);
    final writer = CollectingWriter<Node>(clock);
    replay(recording.calls, clock: clock, writer: writer, times: times);
    for (final at in times) {
      expect(writer.poseAt(node, at), equals(b.writer.poseAt(node, at)));
    }
  });

  test('the engine calls say when it was made, paused and resumed', () {
    final b = bench();
    final calls = <Call<Node>>[];
    b.engine.onCall(calls.add);
    b.clock.to(5);
    final time = b.engine.pausableTime(running: false);
    b.clock.to(9);
    time.resume();
    time.pause();

    final made = calls[0] as PausableTimeCall<Node>;
    expect(made.time, 5);
    expect(made.running, isFalse);
    expect([
      for (final call in calls.skip(1))
        if (call is PauseCall<Node>) (call.time, call.value, call.running),
    ], equals([(9.0, made.value, true), (9.0, made.value, false)]));
  });
}
