import 'dart:math' as math;

/// One step of one element between two neighbouring frames it is seen in.
final class JumpStep {
  /// How far it moved, in its own units.
  final double size;

  /// The time between the two frames, in 1/60 s, at least 1.
  final double frameLength;

  /// The most it may move in this step before it can be a jump.
  final double allowed;

  const JumpStep({
    required this.size,
    required this.frameLength,
    required this.allowed,
  });
}

/// The indices of the jumps in one unbroken run of steps: over `allowed`, and over 3 times the
/// neighbouring steps both in size (motion paced by frames) and in size per 1/60 s (motion paced by time).
List<int> jumpsIn(List<JumpStep> steps) {
  final found = <int>[];
  for (var k = 0; k < steps.length; k += 1) {
    final step = steps[k];
    final before = k > 0 ? steps[k - 1] : null;
    final after = k + 1 < steps.length ? steps[k + 1] : null;
    final nearSize = math.max(before?.size ?? 0, after?.size ?? 0);
    final nearSpeed = math.max(
      before == null ? 0.0 : before.size / before.frameLength,
      after == null ? 0.0 : after.size / after.frameLength,
    );
    if (step.size > step.allowed &&
        step.size > 3 * nearSize &&
        step.size / step.frameLength > 3 * nearSpeed) {
      found.add(k);
    }
  }
  return found;
}
