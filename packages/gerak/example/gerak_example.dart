// A card springs to the right, gets a shake on an add lane that fades out, and is read at fixed times on a
// manual clock: the same calls always give the same frames.
import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

/// Prints each pose it is given.
final class PrintWriter extends Writer<String> {
  final Clock clock;
  PrintWriter(this.clock);

  @override
  void write(String node, Pose pose) => print(
    '${clock.now().toStringAsFixed(0).padLeft(4)} ms  $node  '
    'x ${pose['x']!.toStringAsFixed(1)}  y ${pose['y']!.toStringAsFixed(1)}',
  );

  @override
  void detach(String node, {bool keep = false}) {}
}

void main() {
  final clock = ManualClock();
  final engine = createEngine<String>(clock: clock, writer: PrintWriter(clock));

  final card = engine.element('card', const {'x': 0, 'y': 0});
  card.lane('shake', mode: LaneMode.add);

  card.run(springTo, const SpringToParams(to: {'x': 200}));
  card.run(
    oscillate,
    const OscillateParams(by: {'y': 6}, ms: 160),
    lane: 'shake',
    at: 200,
  );
  // The shake fades out over 200 ms from 600 ms; the spring carries on underneath.
  card.release('shake', ms: 200, at: 600);

  for (var t = 0; t < 12; t++) {
    clock.step(100);
  }
}
