import 'spot.dart';

/// What the motion should show for a step of the machine.
sealed class ArmEffect {
  const ArmEffect();
}

final class Unchanged extends ArmEffect {
  const Unchanged();
}

/// Bring the arm and the ball in, the ball at [spot].
final class Appear extends ArmEffect {
  final Spot spot;
  const Appear(this.spot);
}

/// Spring the ball to [spot], ending any wander.
final class MoveTo extends ArmEffect {
  final Spot spot;
  const MoveTo(this.spot);
}

/// Set the ball drifting.
final class StartWander extends ArmEffect {
  const StartWander();
}
