import 'dart:math' as math;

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

/// How near to and how far from the shoulder a tapped point may be: the arm can't fold flat on
/// itself, and it reaches 3.6 to the wrist.
const reachMin = 0.8;
const reachMax = 3.4;

/// The lowest the ball goes, so it stays above the floor the pedestal stands on.
const floorY = -1.5;

/// [x], [y] in the arm's plane, kept above [floorY] and then moved along the line from the shoulder
/// into the ring the arm can reach. A point on the shoulder itself goes straight out in front.
({double x, double y}) withinReach(double x, double y) {
  final above = math.max(y, floorY);
  final distance = math.sqrt(x * x + above * above);
  if (distance < 1e-9) return (x: reachMin, y: 0);
  final to = distance.clamp(reachMin, reachMax);
  return (x: x * to / distance, y: above * to / distance);
}

/// The middle of the ball's wander, and how far it swings each way.
const wanderCenter = {'x': 1.6, 'y': 1.0};
const wanderSwing = {'x': 1.3, 'y': 1.4};
