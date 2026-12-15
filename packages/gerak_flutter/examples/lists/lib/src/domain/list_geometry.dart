import 'dart:math' as math;

/// The list's shape: each item's height, and how an item of the cover flow poses by its distance to
/// the middle of the list's viewport: level and full size in the middle, tilted away, smaller and
/// fainter toward the edges.
final class ListGeometry {
  /// Each item's height in the list, in px.
  final double extent;

  /// The tilt at the viewport's edge, in degrees.
  final double tilt;

  /// The scale at the viewport's edge.
  final double edgeScale;

  /// The opacity at the viewport's edge.
  final double edgeOpacity;

  /// The perspective distance, in px.
  final double perspective;

  const ListGeometry({
    this.extent = 88,
    this.tilt = 50,
    this.edgeScale = 0.82,
    this.edgeOpacity = 0.3,
    this.perspective = 700,
  });

  /// Padding above and below the items, so the first and last can reach the middle.
  double padding(double viewport) => math.max(0, (viewport - extent) / 2);

  /// Item [index]'s centre minus the viewport's centre, in px, at scroll [offset], when the list is
  /// padded by [padding] above and below.
  double distance(int index, double offset) => index * extent - offset;

  /// The pose at [distance] px from the middle of a [viewport] px tall list.
  Map<String, double> poseAt(double distance, double viewport) {
    final half = math.max(viewport / 2, 1);
    final d = (distance / half).clamp(-1.0, 1.0);
    final away = d.abs();
    return {
      // Below the middle the item leans back at its top, above it at its bottom, like a drum.
      'rotateX': -d * tilt,
      'scale': 1 - (1 - edgeScale) * away,
      'opacity': 1 - (1 - edgeOpacity) * away * away,
      'perspective': perspective,
    };
  }
}
