import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/theater.dart';

/// The smallest app that calls the generic methods of the engine and the theater;
/// web_compile_test.dart compiles it.
void main() {
  final clock = ManualClock();
  final writer = CollectingWriter<String>(clock);
  final engine = createEngine<String>(clock: clock, writer: writer);
  engine.element('box', const {'x': 0})
    ..run(springTo, const SpringToParams(to: {'x': 40}))
    ..removeWith(easeTo, const EaseToParams(to: {'x': 0}, ms: 100));
  const door = Role<bool, Never>('door', at: _doorAt, go: _doorGoes);
  Choreography<bool, Never, String>(
    engine,
    node: (name) => name,
    state: false,
    roles: const [door],
  ).show(true, const [door]);
  clock.step(200);
  print(writer.writes.length);
}

Pose _doorAt(bool open) =>
    open ? const {'x': 40, 'y': 40, 'rotate': 90} : const {};

/// Each kind of way.
Go _doorGoes(bool from, bool to) =>
    const Apart({'x': Go.jump, 'y': Go.glide}, rest: Go.settle);
