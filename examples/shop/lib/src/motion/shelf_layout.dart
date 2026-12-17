import 'dart:math' as math;

import '../domain/catalogue.dart';

/// How far each toy stands from the middle of the round shelf, in scene units.
const shelfRadius = 2.3;

/// The radius of the plate each toy stands on.
const shelfPlateRadius = 0.8;

/// The shelf stand's outer radius and the height of its base below the shelf's top, in scene
/// units, as tool/blender/shelf.py makes it: the front of its foot is the lowest point the shelf
/// shows from the shop's camera.
const standRadius = 3.05;
const standBase = -0.34;

/// How high the top of the tree's star stands above the shelf's top, in scene units: the highest
/// point the shelf shows.
const treeTop = 2.26;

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

/// The carousel's first page. It never scrolls back to page 0 from here, and it is a multiple of
/// every list length, so it shows the first toy whatever the filter. The motion counts pages from
/// it: page 0 is this one.
const carouselBase = 6000;

/// The shelf's turn, in degrees, that brings the toy on carousel [page] to the front, when the
/// carousel repeats [shown] (indices into the catalogue, in shelf order) without end and page 0
/// shows `shown.first`. From one page to the next the shelf turns forward, past any slots the
/// filter hides, so a lap of the shown toys is one whole turn and the shelf never turns back.
double turnAtPage(double page, List<int> shown) {
  if (shown.isEmpty || !page.isFinite) return 0;
  final n = shown.length;
  double slotAt(int p) {
    final lap = (p / n).floor();
    return (lap * catalogue.length + shown[p - lap * n]).toDouble();
  }

  final low = page.floor();
  final a = slotAt(low);
  return (a + (slotAt(low + 1) - a) * (page - low)) * slotTurn;
}

/// The page nearest [page] that shows item [index] of a list [count] long, repeated without end.
int nearestPageOf(int index, int count, double page) {
  final p = page.round();
  if (count < 1) return p;
  final ahead = (index - p) % count;
  final behind = ahead - count;
  return ahead <= -behind ? p + ahead : p + behind;
}
