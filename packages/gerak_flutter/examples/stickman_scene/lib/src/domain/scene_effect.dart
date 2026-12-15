/// What the motion side should do after a transition.
sealed class SceneEffect {
  const SceneEffect();
}

/// Nothing to show.
final class Unchanged extends SceneEffect {
  const Unchanged();
}

/// Play on from the time showing.
final class Play extends SceneEffect {
  const Play();
}

/// Hold the time showing.
final class Pause extends SceneEffect {
  const Pause();
}

/// Show scene time [ms], then play on if [play].
final class Seek extends SceneEffect {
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
