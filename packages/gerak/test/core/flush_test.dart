import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

/// A writer made of functions, as the TS tests' object literals; [onFlush] left out means no flush.
final class _FnWriter extends Writer<String> {
  final void Function(String node) onWrite;
  final void Function(String node) onDetach;
  final void Function()? onFlush;
  _FnWriter({required this.onWrite, required this.onDetach, this.onFlush});

  @override
  void write(String node, Pose pose) => onWrite(node);

  @override
  void detach(String node, {bool keep = false}) => onDetach(node);

  @override
  void flush() => onFlush?.call();
}

void main() {
  group('E17: Writer.flush runs at most once per dirty tick after all writes and detaches', () {
    test(
      'flushes once on the first tick after synchronous element rest writes',
      () {
        final clock = ManualClock(0);
        final log = <String>[];
        final flushes = <double>[];
        final writer = _FnWriter(
          onWrite: (node) => log.add('write:$node'),
          onDetach: (node) => log.add('detach:$node'),
          onFlush: () {
            log.add('flush');
            flushes.add(clock.now());
          },
        );
        final engine = createEngine(clock: clock, writer: writer);
        engine.element('a', {'x': 0});
        engine.element('b', {'x': 0});
        engine.element('c', {'x': 0});

        expect(log, equals(['write:a', 'write:b', 'write:c']));
        expect(flushes, isEmpty);

        clock.step(16);
        expect(log, equals(['write:a', 'write:b', 'write:c', 'flush']));
        expect(flushes, equals([16]));

        clock.step(16);
        expect(flushes, equals([16]));
      },
    );

    test(
      'calls flush once per tick after all moving elements have been written',
      () {
        final clock = ManualClock(0);
        final log = <String>[];
        final writer = _FnWriter(
          onWrite: (node) => log.add('write:$node'),
          onDetach: (node) => log.add('detach:$node'),
          onFlush: () => log.add('flush'),
        );
        final engine = createEngine(clock: clock, writer: writer);
        final a = engine.element('a', {'x': 0});
        final b = engine.element('b', {'x': 0});
        final c = engine.element('c', {'x': 0});
        clock.step(16);
        log.clear();

        a.run(slide, const SlideParams({'x': 20}, 100));
        b.run(slide, const SlideParams({'x': 40}, 100));
        c.run(slide, const SlideParams({'x': 60}, 100));
        clock.step(16);

        expect(log, equals(['write:a', 'write:b', 'write:c', 'flush']));
      },
    );

    test('skips flush on ticks where nothing was written or detached', () {
      final clock = ManualClock(0);
      var flushes = 0;
      final writer = _FnWriter(
        onWrite: (_) {},
        onDetach: (_) {},
        onFlush: () {
          flushes += 1;
        },
      );
      final engine = createEngine(clock: clock, writer: writer);
      final v = engine.value(0);
      final el = engine.element('a', {'x': 0});
      el.run(Move<Object?>((t, _, _, _) => {'x': t}), null, time: v);
      clock.step(16);
      expect(flushes, equals(1));

      v.set(0);
      clock.step(16);
      expect(flushes, equals(1));

      el.lane('extra', mode: LaneMode.add);
      clock.step(16);
      expect(flushes, equals(1));
    });

    test('runs detach before flush on remove without exit', () {
      final clock = ManualClock(0);
      final log = <String>[];
      final writer = _FnWriter(
        onWrite: (node) => log.add('write:$node'),
        onDetach: (node) => log.add('detach:$node'),
        onFlush: () => log.add('flush'),
      );
      final engine = createEngine(clock: clock, writer: writer);
      final el = engine.element('a', {'x': 0});
      clock.step(16);
      log.clear();

      el.remove();
      clock.step(16);

      expect(log, equals(['detach:a', 'flush']));
    });

    test('works cleanly with a writer that omits flush', () {
      final clock = ManualClock(0);
      final writes = <String>[];
      final writer = _FnWriter(onWrite: writes.add, onDetach: (_) {});
      final engine = createEngine(clock: clock, writer: writer);
      final el = engine.element('a', {'x': 0});
      el.run(slide, const SlideParams({'x': 10}, 40));
      clock.step(20);
      el.remove();
      clock.step(20);

      expect(writes.length, greaterThanOrEqualTo(2));
    });
  });
}
