/// What the motion side should do after a transition.
sealed class BumperEffect {
  const BumperEffect();
}

/// Nothing to show.
final class Unchanged extends BumperEffect {
  const Unchanged();
}

/// Play on from the time showing.
final class Play extends BumperEffect {
  const Play();
}

/// Hold the time showing.
final class Pause extends BumperEffect {
  const Pause();
}

/// Show scene time [ms], then play on if [play].
final class Seek extends BumperEffect {
  final double ms;
  final bool play;

  const Seek(this.ms, {required this.play});

  @override
  bool operator ==(Object other) =>
      other is Seek && other.ms == ms && other.play == play;

  @override
  int get hashCode => Object.hash(ms, play);

  @override
  String toString() => 'Seek($ms, play: $play)';
}
