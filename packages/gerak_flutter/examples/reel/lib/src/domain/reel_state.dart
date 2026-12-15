/// Where the reel is: whether it plays, whether it has reached its end, and whether the platform
/// asked for reduced motion.
final class ReelState {
  final bool playing;
  final bool finished;
  final bool reduced;

  const ReelState({
    this.playing = false,
    this.finished = false,
    this.reduced = false,
  });

  ReelState copyWith({bool? playing, bool? finished}) => ReelState(
    playing: playing ?? this.playing,
    finished: finished ?? this.finished,
    reduced: reduced,
  );

  @override
  bool operator ==(Object other) =>
      other is ReelState &&
      other.playing == playing &&
      other.finished == finished &&
      other.reduced == reduced;

  @override
  int get hashCode => Object.hash(playing, finished, reduced);

  @override
  String toString() =>
      'ReelState(playing: $playing, finished: $finished, reduced: $reduced)';
}
