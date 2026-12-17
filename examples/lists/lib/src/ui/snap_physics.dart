import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Scroll physics that end every fling on a multiple of [extent], like a `ListWheelScrollView`'s,
/// for a scroll view with no item widgets of its own.
class SnapPhysics extends ScrollPhysics {
  final double extent;

  const SnapPhysics({required this.extent, super.parent});

  @override
  SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      SnapPhysics(extent: extent, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // Past either end, the parent brings it back.
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    // Where friction alone would stop it, then the nearest stop.
    final coast = FrictionSimulation(0.135, position.pixels, velocity).finalX;
    final target = ((coast / extent).round() * extent).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < tolerance.distance &&
        velocity.abs() < tolerance.velocity) {
      return null;
    }
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}
