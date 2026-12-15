/// What the motion should show after an event.
sealed class HelixEffect {
  const HelixEffect();
}

/// Nothing changed.
final class Unchanged extends HelixEffect {
  const Unchanged();
}

/// Head for spin [target], in items. [follow] is true while a finger holds the helix, so the
/// motion can track it closely instead of springing.
final class SpinTo extends HelixEffect {
  final double target;
  final bool follow;
  const SpinTo(this.target, {this.follow = false});
}

/// Card [index] was chosen, and the helix is turning it to the front.
final class Picked extends HelixEffect {
  final int index;
  const Picked(this.index);
}

/// The tour started, with card [from] at the front.
final class TourStarted extends HelixEffect {
  final int from;
  const TourStarted(this.from);
}

/// The tour ended; browsing goes on from spin [resume].
final class TourEnded extends HelixEffect {
  final double resume;
  const TourEnded(this.resume);
}
