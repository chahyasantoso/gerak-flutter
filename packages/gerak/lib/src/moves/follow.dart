import '../../gerak.dart';
import 'check.dart';

/// Parameters for [follow].
final class FollowParams {
  /// The element to follow.
  final Identified target;

  /// Added to the target's pose, including any difference between the two elements' layout places.
  final Pose offset;

  /// How long the catch takes, in ms; 0 or more.
  final double ms;

  /// The properties followed.
  final List<String> props;

  const FollowParams({
    required this.target,
    this.offset = const {},
    this.ms = 200,
    this.props = const ['x', 'y'],
  });
}

/// Joins `target`'s pose plus `offset` over `ms`, from where the element is and as fast as it moves,
/// then stays on it through every re-aim of the target. It never ends; for a clock run, not a value.
final follow = Move<FollowParams>((t, start, params, world) {
  final ms = params.ms;
  final offset = params.offset;
  checkNumber('follow', 'ms', ms);
  checkFinite('follow', offset);
  if (ms < 0) throw RangeError('follow: ms must be 0 or more.');
  final lead = world.poseOf(params.target, start.at + t);
  final u = ms == 0 ? 1.0 : (t / ms < 1 ? t / ms : 1.0);
  final share = u * u * (3 - 2 * u);
  final Pose pose = {};
  for (final name in params.props) {
    final goal = (lead[name] ?? identity(name)) + (offset[name] ?? 0);
    final own =
        (start.pose[name] ?? identity(name)) +
        ((start.speed[name] ?? 0) * t) / 1000;
    pose[name] = share == 1 ? goal : own + (goal - own) * share;
  }
  return pose;
}, name: 'follow');
