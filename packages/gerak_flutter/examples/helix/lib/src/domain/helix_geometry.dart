import 'dart:math' as math;

/// Where a card sits on the helix. A card's place is `s`, its index minus the spin, in items:
/// 0 is the front, and each later item turns [step] degrees around the axis and climbs [rise]
/// pixels, so card 2 sits above card 1. The whole helix leans back by [tilt] degrees so its coils show. Pure math, no Flutter.
final class HelixGeometry {
  /// Distance from the axis to each card, in pixels.
  final double radius;

  /// Degrees between neighbouring cards.
  final double step;

  /// Pixels each later card climbs along the axis.
  final double rise;

  /// Degrees the helix leans, top toward the viewer, so the coils behind show above the front.
  final double tilt;

  /// How many items from the front a card stays shown; it fades out on the way there.
  final double reach;

  const HelixGeometry({
    this.radius = 240,
    this.step = 32,
    this.rise = 52,
    this.tilt = 14,
    this.reach = 5.5,
  });

  /// Items in one full turn.
  double get itemsPerTurn => 360 / step;

  /// Whether a card at place [s] is shown at all.
  bool shows(double s) => s.abs() < reach;

  /// The pose of a card at place [s]: on the coil, facing out from the axis, leaning with the helix,
  /// larger at the front and fading out toward [reach]. `depth` is 0 at the front and below 0
  /// behind, so painting by depth puts the front card on top. [phase] turns the whole helix about
  /// its axis by that many degrees, as the tour does; 360 is back where it began.
  Map<String, double> poseAt(double s, {double phase = 0}) {
    final degrees = s * step + phase;
    final turn = _radians(degrees);
    final lean = _radians(tilt);
    // On the coil, before the lean: x across, y down the screen, z toward the viewer. Later items
    // climb, so card 2 sits above card 1.
    final x = radius * math.sin(turn);
    final y = -s * rise;
    final z = radius * math.cos(turn) - radius;
    // Lean the top toward the viewer, about the x axis, so the coils behind show above the
    // front: a turn of -tilt, which is the card's own rotateX below.
    final leanY = y * math.cos(lean) + z * math.sin(lean);
    final leanZ = -y * math.sin(lean) + z * math.cos(lean);
    // How close to facing the viewer, 1 at the front and 0 one step or more away.
    final facing = ((degrees + 180) % 360 + 360) % 360 - 180;
    final near = math.max(0.0, 1 - facing.abs() / step);
    final fade = 1 - math.pow((s.abs() / reach).clamp(0.0, 1.0), 3);
    return {
      'x': x,
      'y': leanY,
      'depth': leanZ,
      'rotateY': degrees,
      'rotateX': -tilt,
      'scale': 1 + 0.12 * near,
      'opacity': fade.toDouble(),
    };
  }

  /// The item indices shown around spin [spin], within 0..[count] - 1.
  Iterable<int> shownAround(double spin, int count) sync* {
    final first = math.max(0, (spin - reach).ceil());
    final last = math.min(count - 1, (spin + reach).floor());
    for (var i = first; i <= last; i++) {
      if (shows(i - spin)) yield i;
    }
  }

  static double _radians(double degrees) => degrees * math.pi / 180;
}
