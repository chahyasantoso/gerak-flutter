/// The places the ball can be sent, in the arm's own plane: x along the arm at rest, y up, in the
/// model's units, with the shoulder at the origin. The arm reaches 3.6 to the wrist.
enum Spot {
  front('Front', 2.6, -1.0),
  overhead('Overhead', 0.9, 3.0),
  far('Far', 3.3, 0.9),
  behind('Behind', -1.6, 2.0);

  final String label;
  final double x;
  final double y;
  const Spot(this.label, this.x, this.y);

  /// The ball's pose at this spot.
  Map<String, double> get pose => {'x': x, 'y': y};
}

/// The middle of the ball's wander, and how far it swings each way.
const wanderCenter = {'x': 1.6, 'y': 1.0};
const wanderSwing = {'x': 1.3, 'y': 1.4};
