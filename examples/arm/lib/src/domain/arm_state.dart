import 'spot.dart';

/// Where the demo is: loading the model, holding the ball at a spot, or chasing it as it wanders.
sealed class ArmState {
  const ArmState();
}

final class Loading extends ArmState {
  const Loading();
}

final class Holding extends ArmState {
  final Spot spot;
  const Holding(this.spot);
}

/// Holding the ball at a point that was tapped, already within reach.
final class HoldingPoint extends ArmState {
  final double x;
  final double y;
  const HoldingPoint(this.x, this.y);
}

final class Wandering extends ArmState {
  const Wandering();
}
