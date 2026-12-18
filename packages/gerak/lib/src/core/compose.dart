import 'types.dart';

const _multiplied = {
  'scale',
  'scaleX',
  'scaleY',
  'scaleZ',
  'opacity',
  'visible',
};

/// Whether an `add` lane multiplies this property rather than adding to it.
bool multiplies(String name) => _multiplied.contains(name);

/// The value that changes nothing when combined: 1 where the table multiplies, 0 elsewhere.
double identity(String name) => multiplies(name) ? 1 : 0;

/// Composes one lane's own pose over what is below it, at the lane's weight from 0 to 1.
Pose applyLane(Pose below, Pose own, LaneMode mode, double weight) =>
    applyLaneInto(Pose.of(below), own, mode, weight);

/// [applyLane] written into [pose], the pose below, which the caller owns and no one else reads.
Pose applyLaneInto(Pose pose, Pose own, LaneMode mode, double weight) {
  switch (mode) {
    case LaneMode.replace:
      own.forEach((name, value) {
        if (weight == 1) {
          pose[name] = value;
        } else {
          final under = pose[name] ?? identity(name);
          pose[name] = under + (value - under) * weight;
        }
      });
    case LaneMode.add:
      own.forEach((name, value) {
        final multiplied = multiplies(name);
        final base = multiplied ? 1.0 : 0.0;
        final under = pose[name] ?? base;
        final scaled = weight == 1 ? value : base + (value - base) * weight;
        pose[name] = multiplied ? under * scaled : under + scaled;
      });
  }
  return pose;
}
