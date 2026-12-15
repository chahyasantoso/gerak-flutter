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

final class Wandering extends ArmState {
  const Wandering();
}
