import 'package:flutter_test/flutter_test.dart';
import 'package:motion_art/src/domain/workout.dart';

void main() {
  test('a set counts to its last rep and no further', () {
    Phase phase = const Working(Exercise.squat);
    for (var i = 0; i < Plan.repsPerSet + 2; i++) {
      phase = advance(phase, WorkoutEvent.repDone);
    }
    expect((phase as Working).reps, Plan.repsPerSet);
    expect(phase.isDone, isTrue);
  });

  test('a set is followed by a rest and then the next exercise', () {
    final rest = advance(const Working(Exercise.squat), WorkoutEvent.setOver);
    expect((rest as Resting).upNext, Exercise.row);
    final set = advance(rest, WorkoutEvent.restOver);
    expect((set as Working).exercise, Exercise.row);
    expect(set.reps, 0);
  });

  test('events that mean nothing in a phase leave it as it is', () {
    const working = Working(Exercise.row);
    const resting = Resting(upNext: Exercise.row);
    expect(advance(working, WorkoutEvent.restOver), same(working));
    expect(advance(resting, WorkoutEvent.repDone), same(resting));
    expect(advance(resting, WorkoutEvent.setOver), same(resting));
  });
}
