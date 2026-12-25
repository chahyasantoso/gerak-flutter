/// An exercise with artwork of its own.
enum Exercise {
  squat('Squat'),
  row('Row');

  const Exercise(this.label);

  final String label;

  /// The exercise after this one; the workout goes round.
  Exercise get next => switch (this) {
    Exercise.squat => Exercise.row,
    Exercise.row => Exercise.squat,
  };
}

/// How long the demo's sets and rests are.
abstract final class Plan {
  static const repsPerSet = 5;
  static const restSeconds = 9;
}

/// Where the workout is.
sealed class Phase {
  const Phase();
}

/// In a set, with [reps] done so far.
final class Working extends Phase {
  final Exercise exercise;
  final int reps;
  const Working(this.exercise, {this.reps = 0});

  bool get isDone => reps >= Plan.repsPerSet;
}

/// Between two sets.
final class Resting extends Phase {
  final Exercise upNext;
  const Resting({required this.upNext});
}

/// What can happen in a workout.
enum WorkoutEvent { repDone, setOver, restOver }

/// The phase after [event], or [phase] itself when the event means nothing there.
Phase advance(Phase phase, WorkoutEvent event) => switch ((phase, event)) {
  (Working(isDone: true), WorkoutEvent.repDone) => phase,
  (Working(:final exercise, :final reps), WorkoutEvent.repDone) => Working(
    exercise,
    reps: reps + 1,
  ),
  (Working(:final exercise), WorkoutEvent.setOver) => Resting(
    upNext: exercise.next,
  ),
  (Resting(:final upNext), WorkoutEvent.restOver) => Working(upNext),
  (Working(), WorkoutEvent.restOver) => phase,
  (Resting(), WorkoutEvent.repDone || WorkoutEvent.setOver) => phase,
};
