import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

/// How long an idle takes to fade out once it is turned off, in ms: by then its weight is under a
/// thousandth of what it was.
const idleFadeMs = 1600.0;

/// A toy's idle: small loops, each [parts] element's own, in an `idle` lane that adds to its
/// other moves and fades in and out on a spring. The returned function turns it on while the toy
/// is at the front of the shelf, and off when it leaves. The loops run all along, on [time] when
/// given, so turning the idle on or off never starts one mid-swing. A [PausableTime] that holds
/// while the idle is off, [idleFadeMs] after it was turned off, keeps the loops from costing
/// frames while they show nothing.
void Function(bool on) idleOn<N>(
  Engine<N> engine,
  List<(Element<N>, OscillateParams)> parts, {
  Signal? time,
}) {
  final weight = engine.value(0);
  // A change to this spring changes how long the idle takes to fade out: see [idleFadeMs].
  final faded = engine.smooth(weight, stiffness: 40, damping: 13);
  for (final (element, params) in parts) {
    element
      ..lane('idle', mode: LaneMode.add, order: 3, weightBy: faded)
      ..run(oscillate, params, lane: 'idle', time: time);
  }
  return (on) => weight.set(on ? 1 : 0);
}
