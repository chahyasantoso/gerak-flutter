import 'dart:async';

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

/// A page fade that leaves its `veil` out when it is calm.
final _fade = Move<void>(
  (t, start, _, _) => start.calm
      ? {'opacity': 1}
      : {'opacity': 1, 'veil': (1 - t / 1000).clamp(0, 1)},
  name: 'fade',
);

final class _Observer extends EngineObserver {
  final List<DroppedKeys> dropped = [];

  @override
  void onDroppedKeys(InspectableEngine engine, DroppedKeys event) =>
      dropped.add(event);
}

void main() {
  late _Observer observer;
  late List<String> printed;

  setUp(() {
    printed = [];
    EngineObserver.debugObserver = observer = _Observer();
  });
  tearDown(() => EngineObserver.debugObserver = null);

  void play(void Function(ManualClock clock, Engine<String> engine) body) =>
      runZoned(
        () {
          final clock = ManualClock();
          body(
            clock,
            createEngine<String>(clock: clock, writer: CollectingWriter(clock)),
          );
        },
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => printed.add(line),
        ),
      );

  void expectVeilTold() {
    final dropped = observer.dropped.single;
    expect((dropped.node, dropped.move, dropped.calm), ('page', 'fade', true));
    expect(dropped.keys, {'veil'});
    expect(printed, [
      'gerak: the move "fade" on page stopped returning veil under reduced motion; '
          'return the same keys every time, also when calm',
    ]);
  }

  test('tells of a key a run on a value leaves out once it is calm', () {
    play((clock, engine) {
      final open = engine.value(0);
      engine
          .element('page', const {'opacity': 1, 'veil': 1})
          .run(_fade, null, time: open);
      open.set(1000);
      clock.step(16);
      expect(observer.dropped, isEmpty);
      engine.policy = MotionPolicy.reduced;
      clock.step(16);
      open.set(900);
      clock.step(16);
    });
    expectVeilTold();
  });

  test('tells of a key a run on the clock leaves out once it is calm', () {
    play((clock, engine) {
      engine.element('page', const {}).run(_fade, null);
      clock.step(500);
      engine.policy = MotionPolicy.reduced;
      clock
        ..step(16)
        ..step(16);
    });
    expectVeilTold();
  });

  test('tells of a key left out part way, once a move, for each element', () {
    final blink = Move<void>(
      (t, _, _, _) => t < 100 ? {'x': t, 'y': t} : {'x': t},
      name: 'blink',
    );
    play((clock, engine) {
      engine.element('a', const {}).run(blink, null);
      engine.element('b', const {}).run(blink, null);
      for (var i = 0; i < 20; i += 1) {
        clock.step(16);
      }
    });
    expect([for (final d in observer.dropped) d.node], ['a', 'b']);
    expect(observer.dropped.first.calm, isFalse);
    expect(printed, hasLength(1));
  });

  test('says nothing of a move that keeps its keys, ends or is changed', () {
    play((clock, engine) {
      final element = engine.element('page', const {'x': 0, 'y': 0});
      final run = element.run(
        springTo,
        const SpringToParams(to: {'x': 100, 'y': 50}),
      );
      element.run(
        oscillate,
        const OscillateParams(by: {'rotate': 4}, ms: 300),
        lane: 'sway',
      );
      clock.step(100);
      run.change(const SpringToParams(to: {'x': 40}));
      clock.step(100);
      engine.policy = MotionPolicy.reduced;
      clock
        ..step(16)
        ..step(1000);
      engine.policy = MotionPolicy.full;
      clock.step(16);
    });
    expect(observer.dropped, isEmpty);
    expect(printed, isEmpty);
  });
}
