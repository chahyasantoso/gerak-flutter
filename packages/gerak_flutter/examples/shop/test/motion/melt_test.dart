import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show motionScene;
import 'package:shop/src/motion/melt.dart';

/// Runs [calm] or not melts on a manual clock, the sheets plain names.
({ManualClock clock, CollectingWriter<String> writer, void Function() melt})
_melting({bool calm = false}) {
  final clock = ManualClock();
  final writer = CollectingWriter<String>(clock);
  final engine = createEngine(clock: clock, writer: writer);
  var made = 0;
  final inputs = meltWith(
    motionScene(engine, (name, _) => '$name ${made++}'),
    calm: calm,
  );
  final melt = inputs['melt']!;
  return (clock: clock, writer: writer, melt: () => melt());
}

void _runFor(ManualClock clock, double ms) {
  final end = clock.now() + ms;
  while (clock.now() < end) {
    clock.step(1000 / 60);
  }
}

void main() {
  test('the edge comes down from above the screen to past its bottom', () {
    expect(meltFrontAt(0), lessThan(-0.04));
    expect(meltFrontAt(meltMs * 0.5), inInclusiveRange(0.2, 0.6));
    expect(meltFrontAt(meltMs), greaterThan(1.2));
  });

  test('a sheet melts and goes; a second one melts on its own', () {
    final run = _melting();
    run.melt();
    _runFor(run.clock, 600);
    run.melt();
    _runFor(run.clock, 300);
    final first = run.writer.writes
        .lastWhere((w) => w.node == 'melt sheet 0')
        .pose;
    expect(first['front'], greaterThan(0.2));
    for (var i = 0; i < meltDripCount; i++) {
      expect(first['d$i'], greaterThanOrEqualTo(first['front']!));
    }
    _runFor(run.clock, meltMs);
    expect(run.writer.detached.map((detached) => detached.node), [
      'melt sheet 0',
      'melt sheet 1',
    ]);
  });

  test('with calm the sheet only fades, and goes', () {
    final run = _melting(calm: true);
    run.melt();
    _runFor(run.clock, meltCalmMs / 2);
    final half = run.writer.writes
        .lastWhere((w) => w.node == 'melt sheet 0')
        .pose;
    expect(half['front'], lessThan(-0.04), reason: 'no edge comes in');
    expect(half['opacity'], inExclusiveRange(0, 1));
    _runFor(run.clock, meltCalmMs);
    expect(run.writer.detached.single.node, 'melt sheet 0');
  });
}
