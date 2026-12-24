import 'dart:math' as math;

import 'package:gerak/gerak.dart';

/// A node for the engine tests: compared by identity, named for messages.
final class Node {
  final String name;
  Node(this.name);

  @override
  String toString() => 'Node($name)';
}

final class Bench {
  final ManualClock clock;
  final CollectingWriter<Node> writer;
  final Engine<Node> engine;
  Bench._(this.clock, this.writer, this.engine);
}

Bench bench({double history = 0}) {
  final clock = ManualClock(0);
  final writer = CollectingWriter<Node>(clock);
  return Bench._(
    clock,
    writer,
    createEngine(clock: clock, writer: writer, history: history),
  );
}

/// A clock like a browser's: time moves without drawing, so a call can land between two frames.
final class LooseClock implements Clock {
  double _now = 0;
  List<void Function()> _waiting = [];

  @override
  double now() => _now;

  @override
  void schedule(void Function() tick) {
    if (!_waiting.contains(tick)) _waiting.add(tick);
  }

  void set(double time) {
    _now = time;
  }

  void frame() {
    final ticks = _waiting;
    _waiting = [];
    for (final tick in ticks) {
      tick();
    }
  }
}

final class LooseBench {
  final LooseClock clock;
  final CollectingWriter<Node> writer;
  final Engine<Node> engine;
  LooseBench._(this.clock, this.writer, this.engine);
}

LooseBench looseBench() {
  final clock = LooseClock();
  final writer = CollectingWriter<Node>(clock);
  return LooseBench._(
    clock,
    writer,
    createEngine(clock: clock, writer: writer),
  );
}

List<double> _ascending(Iterable<double> a, Iterable<double> b) =>
    ({...a, ...b}.toList()..sort());

/// Draws a frame at each frame time and makes each call at its own time without drawing one.
void driveLoose(
  LooseClock clock,
  List<double> frameTimes,
  Map<double, void Function()> script,
) {
  final draws = frameTimes.toSet();
  for (final time in _ascending(frameTimes, script.keys)) {
    clock.set(time);
    if (draws.contains(time)) clock.frame();
    script[time]?.call();
  }
}

/// Each frame time of a steady rate up to [until], computed from its index so none drifts.
List<double> frames(double hz, double until) => [
  for (var i = 0; (i * 1000) / hz <= until; i += 1) (i * 1000) / hz,
];

/// Every whole ms from [from] to [until].
List<double> everyMs(double from, double until) => [
  for (var time = from; time <= until; time += 1) time,
];

/// Moves the clock through the frame times and the script's times together, ascending; at each,
/// the tick runs first and then the script's calls for that time.
void drive(
  ManualClock clock,
  List<double> times, [
  Map<double, void Function()> script = const {},
]) {
  for (final time in _ascending(times, script.keys)) {
    if (time > clock.now()) clock.to(time);
    script[time]?.call();
  }
}

/// The property as last written for the node at or before [time], or its rest value if never.
double read(
  CollectingWriter<Node> writer,
  Node node,
  String name,
  double time,
  Pose rest,
) {
  final pose = writer.poseAt(node, time) ?? rest;
  final value = pose[name] ?? rest[name];
  if (value == null) throw StateError('no $name on ${node.name} at $time');
  return value;
}

/// The property at each time.
List<double> track(
  CollectingWriter<Node> writer,
  Node node,
  String name,
  List<double> times,
  Pose rest,
) => [for (final time in times) read(writer, node, name, time, rest)];

/// The largest change between neighbouring samples.
double largestStep(List<double> values) {
  double largest = 0;
  for (var i = 1; i < values.length; i += 1) {
    largest = math.max(largest, (values[i] - values[i - 1]).abs());
  }
  return largest;
}

/// The largest change in step between neighbouring pairs of samples: a speed step, per sample.
double largestSpeedStep(List<double> values) {
  double largest = 0;
  for (var i = 2; i < values.length; i += 1) {
    largest = math.max(
      largest,
      (values[i] - 2 * values[i - 1] + values[i - 2]).abs(),
    );
  }
  return largest;
}

/// The spread of the values, for the checks that motion happened at all.
double travel(List<double> values) =>
    values.isEmpty ? 0 : values.reduce(math.max) - values.reduce(math.min);
