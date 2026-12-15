import 'spot.dart';

/// What can happen to the demo.
sealed class ArmEvent {
  const ArmEvent();
}

/// The model and the scene are ready.
final class Loaded extends ArmEvent {
  const Loaded();
}

/// Send the ball to a spot, for the arm to reach.
final class ReachFor extends ArmEvent {
  final Spot spot;
  const ReachFor(this.spot);
}

/// Send the ball to a point in the arm's plane, such as where the scene was tapped.
final class ReachTo extends ArmEvent {
  final double x;
  final double y;
  const ReachTo(this.x, this.y);
}

/// Let the ball drift around on its own.
final class Wander extends ArmEvent {
  const Wander();
}
