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
///
/// Container-transform pose keys (`width`, `height`, `radius`, `radiusTL`,
/// `radiusTR`, `radiusBR`, `radiusBL`) are explicitly additive (`multiplies`
/// returns `false`, [identity] returns `0`):
/// - In [LaneMode.replace], a lane sets (at `weight == 1`) or interpolates
///   toward the target logical pixel size or corner radius, interpolating from
///   `0` when no lane below defines the key.
/// - In [LaneMode.add], a lane adds a signed logical pixel offset scaled by
///   the lane's `weight` onto the pose below.
bool multiplies(String name) => _multiplied.contains(name);

/// The value that changes nothing when combined: 1 where the table multiplies,
/// 0 elsewhere (including container-transform keys `width`, `height`, `radius`,
/// `radiusTL`, `radiusTR`, `radiusBR`, and `radiusBL`).
double identity(String name) => multiplies(name) ? 1 : 0;

/// Composes one lane's own pose over what is below it, at the lane's weight
/// from 0 to 1.
///
/// Additive keys — including position, rotation, and container-transform keys
/// (`width`, `height`, `radius`, `radiusTL`, `radiusTR`, `radiusBR`,
/// `radiusBL`) — replace/interpolate target logical pixels in
/// [LaneMode.replace] and add weight-scaled signed offsets in [LaneMode.add].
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
