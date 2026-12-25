import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

/// The smallest app that calls the engine's generic methods; web_compile_test.dart compiles it.
void main() {
  final clock = ManualClock();
  final writer = CollectingWriter<String>(clock);
  final engine = createEngine<String>(clock: clock, writer: writer);
  engine.element('box', const {'x': 0})
    ..run(springTo, const SpringToParams(to: {'x': 40}))
    ..removeWith(easeTo, const EaseToParams(to: {'x': 0}, ms: 100));
  clock.step(200);
  print(writer.writes.length);
}
