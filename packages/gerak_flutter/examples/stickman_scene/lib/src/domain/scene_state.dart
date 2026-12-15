import 'scene_script.dart';

/// Where the scene is: the beat showing, whether it plays, how many times it has looped, and
/// whether the platform asked for reduced motion.
final class SceneState {
  final Beat beat;
  final bool playing;
  final int loops;
  final bool reduced;

  const SceneState({
    this.beat = Beat.walk,
    this.playing = false,
    this.loops = 0,
    this.reduced = false,
  });

  SceneState copyWith({Beat? beat, bool? playing, int? loops}) => SceneState(
    beat: beat ?? this.beat,
    playing: playing ?? this.playing,
    loops: loops ?? this.loops,
    reduced: reduced,
  );

  @override
  bool operator ==(Object other) =>
      other is SceneState &&
      other.beat == beat &&
      other.playing == playing &&
      other.loops == loops &&
      other.reduced == reduced;

  @override
  int get hashCode => Object.hash(beat, playing, loops, reduced);

  @override
  String toString() =>
      'SceneState(${beat.name}, playing: $playing, loops: $loops, reduced: $reduced)';
}
