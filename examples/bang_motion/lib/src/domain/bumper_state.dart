import 'bumper_script.dart';

/// Where the bumper is: the beat showing, whether it plays, how many times it has looped, and
/// whether the platform asked for reduced motion.
final class BumperState {
  final Beat beat;
  final bool playing;
  final int loops;
  final bool reduced;

  const BumperState({
    this.beat = Beat.title,
    this.playing = false,
    this.loops = 0,
    this.reduced = false,
  });

  BumperState copyWith({Beat? beat, bool? playing, int? loops}) => BumperState(
    beat: beat ?? this.beat,
    playing: playing ?? this.playing,
    loops: loops ?? this.loops,
    reduced: reduced,
  );

  @override
  bool operator ==(Object other) =>
      other is BumperState &&
      other.beat == beat &&
      other.playing == playing &&
      other.loops == loops &&
      other.reduced == reduced;

  @override
  int get hashCode => Object.hash(beat, playing, loops, reduced);

  @override
  String toString() =>
      'BumperState(${beat.name}, playing: $playing, loops: $loops, reduced: $reduced)';
}
