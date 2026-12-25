import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

const far = SpringToParams(to: {'x': 1000});

void main() {
  group('PausableTime.setRate', () {
    test('passes its ms at the rate from then on', () {
      final b = bench();
      final time = b.engine.pausableTime();
      b.clock.to(100);
      time.setRate(0.25);
      expect(time.current, 100);
      expect(time.rate, 0.25);
      expect(time.speed, 250);
      b.clock.to(500);
      expect(time.current, 200);
      time.setRate(2);
      b.clock.to(600);
      expect(time.current, 400);
    });

    test('turns to the rate evenly over ms', () {
      final b = bench();
      final time = b.engine.pausableTime()..setRate(0.5, ms: 100);
      b.clock.to(50);
      expect(time.rate, closeTo(0.75, 1e-9));
      expect(time.current, closeTo(43.75, 1e-9));
      b.clock.to(100);
      expect(time.rate, 0.5);
      expect(time.current, closeTo(75, 1e-9));
      b.clock.to(300);
      expect(time.current, closeTo(175, 1e-9));
    });

    test('goes on turning after a pause', () {
      final b = bench();
      final time = b.engine.pausableTime()..setRate(0.5, ms: 100);
      b.clock.to(50);
      time.pause();
      b.clock.to(400);
      expect(time.current, closeTo(43.75, 1e-9));
      expect(time.speed, 0);
      expect(time.rate, closeTo(0.75, 1e-9));
      time.resume();
      b.clock.to(450);
      expect(time.current, closeTo(75, 1e-9));
      expect(time.rate, 0.5);
    });

    test('starts at the rate it is made with', () {
      final b = bench();
      final time = b.engine.pausableTime(rate: 0.5);
      b.clock.to(100);
      expect(time.current, 50);
    });

    test('refuses a rate that is not above 0 and an ms below 0', () {
      final time = bench().engine.pausableTime();
      expect(() => time.setRate(0), throwsRangeError);
      expect(() => time.setRate(-1), throwsRangeError);
      expect(() => time.setRate(double.nan), throwsRangeError);
      expect(() => time.setRate(1, ms: -1), throwsRangeError);
      expect(() => bench().engine.pausableTime(rate: 0), throwsRangeError);
    });

    test('draws a slowed run where the same run at full speed was', () {
      final full = bench();
      final slow = bench();
      final card = full.engine.element(Node('full'), const {'x': 0})
        ..springTo({'x': 100});
      final time = slow.engine.pausableTime(rate: 0.25);
      final late = slow.engine.element(Node('slow'), const {'x': 0})
        ..run(springTo, const SpringToParams(to: {'x': 100}), time: time);
      for (var t = 16.0; t < 600; t += 16) {
        full.clock.to(t);
        slow.clock.to(t * 4);
        expect(
          late.inspect().pose['x'],
          closeTo(card.inspect().pose['x']!, 1e-9),
        );
      }
    });

    test('is kept by a recording', () {
      final b = bench();
      final recording = record(b.engine);
      final node = Node('a');
      final time = b.engine.pausableTime(rate: 0.5);
      b.engine.element(node, const {'x': 0}).run(springTo, far, time: time);
      b.clock.to(100);
      time.setRate(0.1, ms: 50);
      final times = [for (var t = 116.0; t < 900; t += 16) t];
      times.forEach(b.clock.to);

      final clock = ManualClock();
      final writer = CollectingWriter<Node>(clock);
      replay(
        recording.calls,
        clock: clock,
        writer: writer,
        times: [100, ...times],
      );
      for (final time in times) {
        expect(writer.poseAt(node, time), b.writer.poseAt(node, time));
      }
    });
  });

  group('A run on a pausable time', () {
    /// The x speed of [element] over the next 0.1 ms of [clock].
    double speedNow(ManualClock clock, Element<Node> element) {
      final before = element.inspect().pose['x']!;
      clock.set(clock.now() + 0.1);
      return (element.inspect().pose['x']! - before) * 10000;
    }

    test(
      'started while it is paused goes on at the speed it was stopped at',
      () {
        final b = bench();
        final time = b.engine.pausableTime();
        final card = b.engine.element(Node('card'), const {'x': 0})
          ..run(springTo, far, time: time);
        b.clock.to(100);
        final before = speedNow(b.clock, card);
        expect(before, greaterThan(1000));
        time.pause();
        b.clock.to(400);
        card.run(springTo, const SpringToParams(to: {'x': -500}), time: time);
        b.clock.to(500);
        // Twice, as from two taps in one pause.
        card.run(springTo, far, time: time);
        b.clock.to(700);
        time.resume();
        expect(speedNow(b.clock, card), closeTo(before, before * 0.04));
      },
    );

    test('started in slow motion keeps the speed it is seen at', () {
      final b = bench();
      final time = b.engine.pausableTime();
      final card = b.engine.element(Node('card'), const {'x': 0})
        ..run(springTo, far, time: time);
      b.clock.to(100);
      time.setRate(0.2);
      b.clock.to(110);
      final before = speedNow(b.clock, card);
      card.run(springTo, const SpringToParams(to: {'x': -500}), time: time);
      expect(speedNow(b.clock, card), closeTo(before, before.abs() * 0.03));
    });

    test('takes over from a run on the clock at the speed it is seen at', () {
      final b = bench();
      final time = b.engine.pausableTime(rate: 0.2);
      final card = b.engine.element(Node('card'), const {'x': 0})
        ..run(springTo, far);
      b.clock.to(100);
      final before = speedNow(b.clock, card);
      card.run(springTo, far, time: time);
      expect(speedNow(b.clock, card), closeTo(before, before.abs() * 0.03));
    });

    test('follows another element after a pause and in slow motion', () {
      final b = bench();
      final time = b.engine.pausableTime();
      final lead = b.engine.element(Node('lead'), const {'x': 0});
      final card = b.engine.element(Node('card'), const {'x': 40})
        ..run(follow, FollowParams(target: lead, ms: 0), time: time);
      b.clock.to(50);
      time.pause();
      b.clock.to(400);
      time
        ..resume()
        ..setRate(0.3);
      lead.run(springTo, far);
      for (var t = 416.0; t < 700; t += 16) {
        b.clock.to(t);
        expect(card.inspect().pose['x'], lead.inspect().pose['x']);
      }
    });
  });
}
