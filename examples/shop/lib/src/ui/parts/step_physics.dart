import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Pages that go no further forward than the page [furthest] gives, whether dragged, flicked or
/// sent. Back is always free, and pages already past it stay where they are.
///
/// [furthest] is read as the pages move, so it may change without new physics.
class StepPhysics extends ScrollPhysics {
  final int Function() furthest;

  const StepPhysics({required this.furthest, super.parent});

  @override
  StepPhysics applyTo(ScrollPhysics? ancestor) =>
      StepPhysics(furthest: furthest, parent: buildParent(ancestor));

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final end = math.max(
      position.pixels,
      furthest() * position.viewportDimension,
    );
    if (value > end) return value - end;
    return super.applyBoundaryConditions(position, value);
  }
}
