import 'types.dart';

const _multiplied = {'scale', 'scaleX', 'scaleY', 'scaleZ', 'opacity'};

/// Whether an `add` lane multiplies this property rather than adding to it.
bool multiplies(String name) => _multiplied.contains(name);

/// The value that changes nothing when combined: 1 where the table multiplies, 0 elsewhere.
double identity(String name) => multiplies(name) ? 1 : 0;

/// Composes one lane's own pose over what is below it, at the lane's weight from 0 to 1.
Pose applyLane(Pose below, Pose own, LaneMode mode, double weight) {
  final out = Pose.of(below);
  for (final MapEntry(key: name, :value) in own.entries) {
    final under = below[name] ?? identity(name);
    switch (mode) {
      case LaneMode.replace:
        out[name] = weight == 1 ? value : under + (value - under) * weight;
      case LaneMode.add:
        final base = identity(name);
        final scaled = weight == 1 ? value : base + (value - base) * weight;
        out[name] = multiplies(name) ? under * scaled : under + scaled;
    }
  }
  return out;
}
