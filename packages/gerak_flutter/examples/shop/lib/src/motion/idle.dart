import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

/// A toy's idle: small loops, each [parts] element's own, in an `idle` lane that adds to its
/// other moves and fades in and out on a spring. The returned function turns it on while the toy
/// is at the front of the shelf, and off when it leaves. The loops run all along, so turning the
/// idle on or off never starts one mid-swing.
void Function(bool on) idleOn<N>(
  Engine<N> engine,
  List<(Element<N>, OscillateParams)> parts,
) {
  final weight = engine.value(0);
  final faded = engine.smooth(weight, stiffness: 40, damping: 13);
  for (final (element, params) in parts) {
    element
      ..lane('idle', mode: LaneMode.add, order: 3, weightBy: faded)
      ..run(oscillate, params, lane: 'idle');
  }
  return (on) => weight.set(on ? 1 : 0);
}
