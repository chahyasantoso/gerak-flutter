import 'package:flutter/foundation.dart';

import '../domain/workout.dart';
import '../motion/artwork.dart';

/// Calls [fn] after [ms], and returns a function that calls it off.
typedef After = void Function() Function(double ms, void Function() fn);

/// Who counts the reps.
enum Pace {
  /// The demo counts by itself, like a video that plays.
  playing,

  /// Only the button counts.
  byHand;

  Pace get other => switch (this) {
    Pace.playing => Pace.byHand,
    Pace.byHand => Pace.playing,
  };
}

/// Holds where the workout is, plays each change on the artwork, and keeps the demo going.
final class WorkoutController extends ChangeNotifier {
  final Artwork _artwork;
  final After _after;
  Phase _phase = const Working(Exercise.squat);
  Pace _pace = Pace.playing;
  void Function()? _callOff;

  WorkoutController({required this._artwork, required this._after}) {
    _artwork.show(_phase);
    _planNext(_Wait.settle);
  }

  Phase get phase => _phase;
  Pace get pace => _pace;

  /// The big button: counts a rep, or ends the rest early.
  void press() {
    switch (_phase) {
      case Working():
        _send(WorkoutEvent.repDone, then: _Wait.handsOff);
      case Resting():
        _send(WorkoutEvent.restOver, then: _Wait.settle);
    }
  }

  void togglePace() {
    _pace = _pace.other;
    _planNext(_Wait.beat);
    notifyListeners();
  }

  void _send(WorkoutEvent event, {required _Wait then}) {
    final next = advance(_phase, event);
    if (identical(next, _phase)) return;
    _phase = next;
    switch (event) {
      case WorkoutEvent.repDone:
        if (next case Working(:final reps)) _artwork.rep(reps.toDouble());
      case WorkoutEvent.setOver || WorkoutEvent.restOver:
        _artwork.show(next);
    }
    _planNext(then);
    notifyListeners();
  }

  /// Plans what happens if nobody presses anything.
  void _planNext(_Wait wait) {
    switch (_phase) {
      case Working(isDone: true):
        _plan(_lastRepMs, WorkoutEvent.setOver, then: _Wait.settle);
      case Working(:final exercise):
        switch (_pace) {
          case Pace.playing:
            _plan(wait.msFor(exercise), WorkoutEvent.repDone, then: _Wait.beat);
          case Pace.byHand:
            _callOff?.call();
            _callOff = null;
        }
      case Resting():
        // A rest runs on when the pace changes; only its start plans its end.
        if (wait == _Wait.settle) {
          _plan(
            Plan.restSeconds * 1000,
            WorkoutEvent.restOver,
            then: _Wait.settle,
          );
        }
    }
  }

  void _plan(double ms, WorkoutEvent event, {required _Wait then}) {
    _callOff?.call();
    _callOff = _after(ms, () => _send(event, then: then));
  }

  @override
  void dispose() {
    _callOff?.call();
    super.dispose();
  }
}

/// Long enough for the last rep to come up before the rest begins.
const _lastRepMs = 1650.0;

/// How long the demo waits before it counts the next rep.
enum _Wait {
  /// After a rep of its own.
  beat,

  /// After a new scene, so it can be seen first.
  settle,

  /// After a press, so whoever pressed keeps the count.
  handsOff;

  double msFor(Exercise exercise) => switch (this) {
    _Wait.beat => switch (exercise) {
      Exercise.squat => 2150,
      Exercise.row => 1750,
    },
    _Wait.settle => 2100,
    _Wait.handsOff => 5000,
  };
}
