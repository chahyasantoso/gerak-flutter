import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/src/core/value.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

const Pose rest = {'x': 0};

final trackX = Move<Null>((t, _, _, _) => {'x': t});

Move<SpringToParams> captureSpring(void Function(Start start) onStart) =>
    Move<SpringToParams>((t, start, params, world) {
      if (t == 0) onStart(start);
      return springTo(t, start, params, world);
    });

Matcher throwsMatching(String pattern) => throwsA(
  predicate(
    (Object? e) => RegExp(pattern).hasMatch('$e'),
    'an error matching /$pattern/',
  ),
);

void main() {
  group('E39: engine.smooth', () {
    test(
      'matches the closed-form spring from its source\'s sets at every time',
      () {
        final b = bench();
        final source = b.engine.value(10);
        final smoothed = b.engine.smooth(source);
        const options = SpringOptions(
          stiffness: springStiffness,
          damping: springDamping,
        );

        expect(smoothed.current, 10);
        expect(smoothed.speed, 0);

        b.clock.to(50);
        source.set(110);
        for (final dt in [0.0, 16.0, 50.0, 120.0, 250.0]) {
          b.clock.to(50 + dt);
          final expected = spring(-100, 0, dt / 1000, options);
          expect(smoothed.current, closeTo(110 + expected.offset, 0.5e-10));
          expect(smoothed.speed, closeTo(expected.speed, 0.5e-10));
        }
      },
    );

    test(
      'keeps current and speed continuous across a source set mid-travel',
      () {
        final b = bench();
        const options = SpringOptions(stiffness: 200, damping: 20);
        final source = b.engine.value(0);
        final smoothed = b.engine.smooth(
          source,
          stiffness: options.stiffness,
          damping: options.damping,
        );

        source.set(100);
        b.clock.to(120);
        final beforeCurrent = smoothed.current;
        final beforeSpeed = smoothed.speed;
        expect(beforeCurrent, greaterThan(10));
        expect(beforeSpeed, greaterThan(0));

        source.set(40);
        expect(smoothed.current, beforeCurrent);
        expect(smoothed.speed, beforeSpeed);

        b.clock.to(150);
        final expected = spring(
          beforeCurrent - 40,
          beforeSpeed,
          30 / 1000,
          options,
        );
        expect(smoothed.current, closeTo(40 + expected.offset, 0.5e-10));
        expect(smoothed.speed, closeTo(expected.speed, 0.5e-10));
      },
    );

    test('lands exactly on the last number with speed 0 at landing time', () {
      final b = bench();
      const options = SpringOptions(
        stiffness: springStiffness,
        damping: springDamping,
      );
      final source = b.engine.value(0);
      final smoothed = b.engine.smooth(
        source,
        stiffness: options.stiffness,
        damping: options.damping,
      );

      b.clock.to(20);
      source.set(100);
      final lands = 20 + springLanding(-100, 0, options);

      b.clock.to(lands - 1);
      expect(smoothed.speed, isNot(0));

      b.clock.to(lands);
      expect(smoothed.current, 100);
      expect(smoothed.speed, 0);

      b.clock.to(lands + 500);
      expect(smoothed.current, 100);
      expect(smoothed.speed, 0);
    });

    test(
      'reads the same on a 16 ms clock, a 33 ms clock and a straight jump',
      () {
        ({double current, double speed, double x}) sample(double? step) {
          final b = bench();
          final node = Node('box');
          final source = b.engine.value(0);
          final smoothed = b.engine.smooth(source);
          b.engine.element(node, rest).run(trackX, null, time: smoothed);
          source.set(100);
          if (step == null) {
            b.clock.to(120);
            source.set(30);
            b.clock.to(240);
          } else {
            for (var t = step; t < 120; t += step) {
              b.clock.to(t);
            }
            b.clock.to(120);
            source.set(30);
            for (var t = 120 + step; t < 240; t += step) {
              b.clock.to(t);
            }
            b.clock.to(240);
          }
          return (
            current: smoothed.current,
            speed: smoothed.speed,
            x: read(b.writer, node, 'x', 240, rest),
          );
        }

        final at16 = sample(16);
        final at33 = sample(33);
        final straight = sample(null);

        expect(at16, equals(straight));
        expect(at33, equals(straight));
      },
    );

    test('leaves speed 0 and the clock idle when two sets at one time return it to where it was', () {
      final b = bench();
      final node = Node('idle');
      final source = b.engine.value(0);
      final smoothed = b.engine.smooth(source);
      b.engine.element(node, rest).run(trackX, null, time: smoothed);

      b.clock.to(50);
      expect(b.clock.pending(), false);

      source.set(100);
      source.set(0);
      expect(smoothed.current, 0);
      expect(smoothed.speed, 0);

      b.clock.to(51);
      expect(b.clock.pending(), false);
      expect(read(b.writer, node, 'x', 51, rest), 0);

      // A number and a far one do not round back to the first through the dropped segment.
      final far = b.engine.value(0.1);
      final near = b.engine.smooth(far);
      far.set(1e9);
      far.set(0.1);
      expect(near.current, 0.1);
      expect(near.speed, 0);
    });

    test('keeps ticks coming until landing for a run and a weighted lane, then goes idle; a stopped run goes idle', () {
      const options = SpringOptions(
        stiffness: springStiffness,
        damping: springDamping,
      );
      final landing = springLanding(-100, 0, options);

      // Run on smoothed value
      {
        final b = bench();
        final source = b.engine.value(0);
        final smoothed = b.engine.smooth(
          source,
          stiffness: options.stiffness,
          damping: options.damping,
        );
        b.engine.element(Node('run'), rest).run(trackX, null, time: smoothed);
        b.clock.to(16);
        expect(b.clock.pending(), false);

        source.set(100);
        b.clock.to(16 + landing / 2);
        expect(b.clock.pending(), true);

        b.clock.to(16 + landing);
        expect(b.clock.pending(), false);
      }

      // Lane weighted by smoothed value
      {
        final b = bench();
        final source = b.engine.value(0);
        final smoothed = b.engine.smooth(
          source,
          stiffness: options.stiffness,
          damping: options.damping,
        );
        final el = b.engine.element(Node('weighted'), rest);
        el.lane('lift', mode: LaneMode.add, weightBy: smoothed);
        el.run(
          Move<Null>((_, _, _, _) => {'x': 50}),
          null,
          lane: 'lift',
          time: b.engine.value(0),
        );
        b.clock.to(16);
        expect(b.clock.pending(), false);

        source.set(1);
        final weightLanding = springLanding(-1, 0, options);
        b.clock.to(16 + weightLanding / 2);
        expect(b.clock.pending(), true);

        b.clock.to(16 + weightLanding);
        expect(b.clock.pending(), false);
      }

      // Stopped run on smoothed value goes idle even while smoothed value is still settling
      {
        final b = bench();
        final source = b.engine.value(0);
        final smoothed = b.engine.smooth(
          source,
          stiffness: options.stiffness,
          damping: options.damping,
        );
        final run = b.engine
            .element(Node('stopped'), rest)
            .run(trackX, null, time: smoothed);
        b.clock.to(16);
        source.set(100);
        b.clock.to(50);
        expect(b.clock.pending(), true);

        run.stop();
        b.clock.to(51);
        expect(b.clock.pending(), false);
      }
    });

    test('hands over to springTo at the smoothed value\'s speed 1 ms and 0.2 ms after a source set', () {
      for (final dt in [1.0, 0.2]) {
        final b = bench();
        final node = Node('takeover-$dt');
        final source = b.engine.value(0);
        final smoothed = b.engine.smooth(source);
        final el = b.engine.element(node, rest);
        el.run(trackX, null, time: smoothed);

        b.clock.to(50);
        source.set(100);
        b.clock.to(50 + dt);

        final expectedPose = smoothed.current;
        final expectedSpeed = smoothed.speed;
        expect(expectedSpeed, greaterThan(0));

        Start? captured;
        el.run(
          captureSpring((s) {
            captured = s;
          }),
          const SpringToParams(to: {'x': 200}),
        );

        expect(captured?.pose['x'], closeTo(expectedPose, 0.5e-10));
        expect(captured?.speed['x'], closeTo(expectedSpeed, 0.5e-6));
      }
    });

    test('throws a RangeError naming scrub once and drops the run when a move on it returns null', () {
      final b = bench();
      final node = Node('bad');
      final source = b.engine.value(0);
      final smoothed = b.engine.smooth(source);
      final ending = Move<Null>((t, _, _, _) => t > 50 ? null : {'x': t});
      b.engine.element(node, rest).run(ending, null, time: smoothed);

      b.clock.to(16);
      source.set(100);

      Object? thrown;
      for (double t = 32; t <= 400; t += 16) {
        try {
          b.clock.to(t);
        } catch (error) {
          if (thrown != null) throw StateError('expected only one throw');
          thrown = error;
        }
      }

      expect(thrown, isA<RangeError>());
      if (thrown is RangeError) {
        expect(
          '${thrown.message}',
          matches(RegExp('scrub', caseSensitive: false)),
        );
      }
      // Run was dropped, so element returned to rest.
      expect(read(b.writer, node, 'x', 400, rest), 0);
    });

    test('keeps its segments bounded over 10 000 sets', () {
      final source = SetValueState(0, 0);
      final smoothed = SmoothValueState(
        1,
        source,
        0,
        const SpringOptions(stiffness: springStiffness, damping: springDamping),
      );

      for (var i = 1; i <= 10000; i += 1) {
        setValue(source, i.toDouble(), i.toDouble(), i - 200.0);
      }

      expect(smoothed.segments.length, lessThanOrEqualTo(205));
      expect(valueAt(smoothed, 10000), greaterThan(9000));
    });

    test('shows the same poses in a timeline playing at 60 fps, 30 fps, and seeking forward and back', () {
      final box = Node('box');
      void build(Engine<Node> engine) {
        final source = engine.value(0);
        final smoothed = engine.smooth(source);
        engine.element(box, rest).run(trackX, null, time: smoothed);
        source.set(100);
      }

      Pose? playAtFps(double fps, double until) {
        final clock = ManualClock(0);
        final writer = CollectingWriter<Node>(clock);
        final timeline = createTimeline<Node>(
          clock: clock,
          writer: writer,
          ms: 1000,
          build: build,
        );
        timeline.play();
        final steps = ((until * fps) / 1000).round();
        for (var i = 1; i <= steps; i += 1) {
          clock.to((i * 1000) / fps);
        }
        return writer.poseAt(box, double.infinity);
      }

      final at60 = playAtFps(60, 200);
      final at30 = playAtFps(30, 200);

      final seekClock = ManualClock(0);
      final seekWriter = CollectingWriter<Node>(seekClock);
      final timeline = createTimeline<Node>(
        clock: seekClock,
        writer: seekWriter,
        ms: 1000,
        build: build,
      );
      timeline.seek(200);
      final atForward = seekWriter.poseAt(box, double.infinity);

      timeline.seek(600);
      timeline.seek(200);
      final atBack = seekWriter.poseAt(box, double.infinity);

      expect(at60?['x'], greaterThan(50));
      expect(at30, equals(at60));
      expect(atForward, equals(at60));
      expect(atBack, equals(at60));
    });

    test('throws before emitting any call for bad options, a foreign source, or a smoothed source', () {
      final b = bench();
      final other = bench();
      final source = b.engine.value(0);
      final smoothed = b.engine.smooth(source);
      final foreign = other.engine.value(0);

      final calls = <Call<Node>>[];
      b.engine.onCall((call) {
        calls.add(call);
      });

      for (final bad in <({double? stiffness, double? damping})>[
        (stiffness: 0, damping: null),
        (stiffness: -10, damping: null),
        (stiffness: double.nan, damping: null),
        (stiffness: double.infinity, damping: null),
        (stiffness: null, damping: 0),
        (stiffness: null, damping: -5),
        (stiffness: null, damping: double.nan),
        (stiffness: null, damping: double.infinity),
      ]) {
        expect(
          () => b.engine.smooth(
            source,
            stiffness: bad.stiffness,
            damping: bad.damping,
          ),
          throwsRangeError,
        );
      }

      // TS throws TypeError; the Dart engine throws ArgumentError for a foreign value.
      expect(() => b.engine.smooth(foreign), throwsArgumentError);
      // A smoothed signal is not a Value, so Dart's own type check refuses it, as TS's Reflect.apply did.
      expect(
        () => Function.apply(b.engine.smooth, [smoothed]),
        throwsA(isA<TypeError>()),
      );
      expect(calls, isEmpty);
      // Ids so far: the source 0, the smoothed value 1; a refused smooth takes none.
      expect(b.engine.element(Node('next'), rest).id, 2);
    });

    test('refuses a change whose move returns null for the smoothed number, keeping the run', () {
      final b = bench();
      final node = Node('changed');
      final source = b.engine.value(80);
      final smoothed = b.engine.smooth(source);
      final until = Move<double>(
        (t, _, until, _) => t > until ? null : {'x': t},
      );
      final run = b.engine
          .element(node, rest)
          .run(until, 100.0, time: smoothed);
      b.clock.to(16);
      expect(() => run.change(50.0), throwsMatching('scrub'));
      b.clock.to(32);
      expect(read(b.writer, node, 'x', 32, rest), 80);
    });
  });

  group('E78: jump and cut', () {
    test('lands smoothed followers at speed 0 on set(v, { jump: true }), resets value speed, and starts next clock run from rest', () {
      final b = bench();
      final node = Node('box');
      final source = b.engine.value(0);
      final smoothed = b.engine.smooth(source);
      final el = b.engine.element(node, rest);
      el.run(trackX, null, time: smoothed);

      b.clock.to(16);
      source.set(0);
      b.clock.to(24);
      source.set(100);
      b.clock.to(32);
      expect(smoothed.current, greaterThan(0));
      expect(smoothed.current, lessThan(100));
      expect(smoothed.speed, greaterThan(0));
      expect(source.speed, greaterThan(0));

      source.set(500, jump: true);
      expect(smoothed.current, 500);
      expect(smoothed.speed, 0);
      expect(source.speed, 0);

      Start? captured;
      el.run(
        captureSpring((s) {
          captured = s;
        }),
        const SpringToParams(to: {'x': 600}),
      );
      expect(captured?.pose['x'], 500);
      expect(captured?.speed['x'], 0);

      // A normal set still springs.
      final second = b.engine.value(0);
      final follower = b.engine.smooth(second);
      second.set(100);
      b.clock.to(48);
      expect(follower.current, greaterThan(0));
      expect(follower.current, lessThan(100));
    });

    test('calls writer.cut once before write for marked elements only, on jump and cut()', () {
      final clock = ManualClock(0);
      final log = <String>[];
      final engine = createEngine<Node>(clock: clock, writer: _LogWriter(log));
      final v = engine.value(0);
      final s = engine.smooth(v);
      final onValue = engine.element(Node('val'), rest);
      final onSmooth = engine.element(Node('smooth'), rest);
      final reader = engine.element(Node('reader'), rest);
      final other = engine.element(Node('other'), rest);

      onValue.run(trackX, null, time: v);
      onSmooth.run(trackX, null, time: s);
      reader.run(
        Move<Null>(
          (_, _, _, world) => {
            'x': world.poseOf(onValue, clock.now())['x'] ?? 0,
          },
        ),
        null,
      );
      clock.to(16);
      log.clear();

      v.set(200, jump: true);
      other.cut();
      other.run(Move<Null>((_, _, _, _) => {'x': 50}), null);
      clock.to(32);

      expect(log.indexOf('cut:val'), greaterThanOrEqualTo(0));
      expect(log.indexOf('cut:val'), lessThan(log.indexOf('write:val')));
      expect(log.indexOf('cut:smooth'), greaterThanOrEqualTo(0));
      expect(log.indexOf('cut:smooth'), lessThan(log.indexOf('write:smooth')));
      expect(log.indexOf('cut:other'), greaterThanOrEqualTo(0));
      expect(log.indexOf('cut:other'), lessThan(log.indexOf('write:other')));
      expect(log.contains('cut:reader'), false);

      // Cleared after the tick.
      log.clear();
      v.set(210);
      clock.to(48);
      expect(log.any((entry) => entry.startsWith('cut:')), false);
    });
  });
}

final class _LogWriter extends Writer<Node> {
  final List<String> log;
  _LogWriter(this.log);

  @override
  void write(Node node, Pose pose) => log.add('write:${node.name}');

  @override
  void cut(Node node) => log.add('cut:${node.name}');

  @override
  void detach(Node node, {bool keep = false}) {}
}
