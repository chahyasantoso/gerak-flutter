/// Where the user's pointer stands: whether it is drawing rings on the lake, where it left the last
/// one, and how many rings and gusts it has made.
final class LandscapeState {
  /// When true, the scene holds still and the pointer does nothing.
  final bool reduced;

  /// Whether a press on the lake is being dragged.
  final bool drawing;

  /// The last ring, in the lake's pixels; null before the first ring of a drag.
  final ({double x, double y})? lastRing;

  final int rings;
  final int gusts;

  const LandscapeState({
    this.reduced = false,
    this.drawing = false,
    this.lastRing,
    this.rings = 0,
    this.gusts = 0,
  });

  LandscapeState copyWith({
    bool? drawing,
    ({double x, double y})? Function()? lastRing,
    int? rings,
    int? gusts,
  }) => LandscapeState(
    reduced: reduced,
    drawing: drawing ?? this.drawing,
    lastRing: lastRing == null ? this.lastRing : lastRing(),
    rings: rings ?? this.rings,
    gusts: gusts ?? this.gusts,
  );

  @override
  bool operator ==(Object other) =>
      other is LandscapeState &&
      other.reduced == reduced &&
      other.drawing == drawing &&
      other.lastRing == lastRing &&
      other.rings == rings &&
      other.gusts == gusts;

  @override
  int get hashCode => Object.hash(reduced, drawing, lastRing, rings, gusts);

  @override
  String toString() =>
      'LandscapeState(reduced: $reduced, drawing: $drawing, rings: $rings, gusts: $gusts)';
}
