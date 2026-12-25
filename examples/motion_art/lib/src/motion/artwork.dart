import 'package:gerak/tools.dart';

import '../domain/workout.dart';
import 'cast.dart';
import 'rest_scene.dart';
import 'row_scene.dart';
import 'scene.dart';
import 'squat_scene.dart';

/// What the app can ask of the artwork.
final class Artwork {
  final Input0 squat;
  final Input0 row;
  final Input<double> rest;
  final Input<double> rep;
  const Artwork._({
    required this.squat,
    required this.row,
    required this.rest,
    required this.rep,
  });

  /// Brings in the scene for [phase], at its start.
  void show(Phase phase) {
    switch (phase) {
      case Working(exercise: Exercise.squat):
        squat();
      case Working(exercise: Exercise.row):
        row();
      case Resting():
        rest(Plan.restSeconds.toDouble());
    }
  }

  /// The same inputs by name, for the motion check.
  MotionInputs get inputs => inputsOf([squat, row, rest, rep]);
}

/// The artwork on [scene]: a scene per exercise and one for rest, each taking the ball and the line
/// over from the last.
Artwork artworkWith<N>(MotionScene<N> scene) {
  final cast = Cast<N>(scene);
  ArtScene? current;
  void change(ArtScene Function(Cast<N> cast) next) {
    current?.leave();
    current = next(cast);
  }

  return Artwork._(
    squat: Input0('squat', () => change(SquatScene.new)),
    row: Input0('row', () => change(RowScene.new)),
    rest: Input(
      'rest',
      (double seconds) =>
          change((cast) => RestScene(cast, seconds: seconds.round())),
    ),
    rep: Input('rep', (double count) {
      if (current case final ExerciseScene scene) scene.rep(count.round());
    }),
  );
}

/// The artwork as a motion, for `dart run gerak:check`.
MotionInputs artwork<N>(MotionScene<N> scene) => artworkWith(scene).inputs;
