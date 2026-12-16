import 'dart:math' as math;

import '../domain/catalogue.dart';

/// How far each toy stands from the middle of the round shelf, in scene units.
const shelfRadius = 2.3;

/// The turn between two neighbouring toys on the shelf, in degrees.
final double slotTurn = 360 / catalogue.length;

/// Where toy [index] stands on the shelf, before the shelf turns: x, z and the turn about y that
/// faces it outwards. Slot 0 stands at the front, nearest the camera, which looks along +z.
({double x, double z, double rotateY}) slotOf(int index) {
  final angle = index * slotTurn;
  final radians = angle * math.pi / 180;
  return (
    x: shelfRadius * math.sin(radians),
    z: -shelfRadius * math.cos(radians),
    rotateY: -angle,
  );
}

/// The shelf's turn, in degrees, that brings toy [index] to the front.
double frontTurnOf(double index) => index * slotTurn;

/// Which toy the list shows at [share] of its scroll, as a fractional index into the catalogue:
/// the list's first shown card is at 0 and its last at 1, and [shown] (indices into the
/// catalogue) always stand side by side.
double indexAt(double share, List<int> shown) {
  if (shown.isEmpty) return 0;
  final s = share.isNaN ? 0.0 : share.clamp(0.0, 1.0);
  return shown.first + s * (shown.length - 1);
}
