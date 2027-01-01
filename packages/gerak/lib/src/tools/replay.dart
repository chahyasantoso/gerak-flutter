import '../../gerak.dart';

/// The calls [record] kept, and a function that stops recording.
final class Recording<N> {
  /// Every call since recording began, in order.
  final List<Call<N>> calls;
  final void Function() stop;
  const Recording(this.calls, this.stop);
}

/// Keeps every call the engine makes from now on, in order, until `stop`.
///
/// On an engine under reduced motion the first call kept is a [PolicyCall] that says so, at the
/// time of the call after it, since [replay] starts under [MotionPolicy.full].
Recording<N> record<N>(Engine<N> engine) {
  final calls = <Call<N>>[];
  final policy = engine.policy;
  final stop = engine.onCall((call) {
    if (calls.isEmpty && policy.isReduced) {
      calls.add(PolicyCall<N>(call.time, policy));
    }
    calls.add(call);
  });
  return Recording(calls, stop);
}

/// A recording that names an element, run or value no earlier call made.
final class ReplayError extends Error {
  /// What the recording named that no earlier call made.
  final String message;
  ReplayError(this.message);

  @override
  String toString() => message;
}

T _known<T>(Map<int, T> map, int id, String what) {
  final found = map[id];
  if (found == null) {
    throw ReplayError('replay: no $what $id was recorded before it');
  }
  return found;
}

/// Makes the recorded calls on a fresh engine: a frame at each of [times], each call at its own time
/// without one, and at a time with both, the frame first. A call that threw when recorded is skipped.
void replay<N>(
  List<Call<N>> calls, {
  required ManualClock clock,
  required Writer<N> writer,
  required List<double> times,
}) {
  final engine = createEngine(
    clock: clock,
    writer: writer,
    history: calls.any((call) => call is RewindCall<N>) ? double.infinity : 0,
  );
  final elements = <int, Element<N>>{};
  final runs = <int, Run<Object?>>{};
  final values = <int, Value>{};
  final signals = <int, Signal>{};
  final pausables = <int, PausableTime>{};

  void apply(Call<N> call) {
    switch (call) {
      case ElementCall<N>(:final element, :final node, :final rest):
        elements[element] = engine.element(node, rest);
      case LaneCall<N>(
        :final element,
        :final name,
        :final mode,
        :final order,
        :final weight,
      ):
        final el = _known(elements, element, 'element');
        switch (weight) {
          case null:
            el.lane(name, mode: mode, order: order);
          case FixedWeight(:final n):
            el.lane(name, mode: mode, order: order, weight: n);
          case ValueWeight(:final value):
            el.lane(
              name,
              mode: mode,
              order: order,
              weightBy: _known(signals, value, 'value'),
            );
        }
      case ReleaseCall<N>(:final element, :final name, :final ms, :final at):
        _known(elements, element, 'element').release(name, ms: ms, at: at);
      case RunCall<N>(
        :final element,
        :final run,
        :final lane,
        :final at,
        :final value,
        :final bound,
      ):
        final el = _known(elements, element, 'element');
        final time = value == null ? null : _known(signals, value, 'value');
        runs[run] = bound<Run<Object?>>(
          <P>(Move<P> move, P params) =>
              el.run<P>(move, params, lane: lane, at: at, time: time),
        );
      case ChangeCall<N>(:final run, :final params):
        _known(runs, run, 'run').change(params);
      case StopCall<N>(:final run):
        _known(runs, run, 'run').stop();
      case CutCall<N>(:final element):
        _known(elements, element, 'element').cut();
      case RemoveCall<N>(:final element, :final exit, :final at, :final now):
        final el = _known(elements, element, 'element');
        if (exit == null) {
          el.remove(at: at, now: now);
        } else {
          exit<void>(
            <P>(Move<P> move, P params) =>
                el.removeWith<P>(move, params, at: at),
          );
        }
      case StayCall<N>(:final element):
        _known(elements, element, 'element').stay();
      case ValueCall<N>(
        :final value,
        :final initial,
        :final min,
        :final max,
        :final give,
      ):
        final created = engine.value(initial, min: min, max: max, give: give);
        values[value] = created;
        signals[value] = created;
      case SmoothCall<N>(
        :final value,
        :final source,
        :final stiffness,
        :final damping,
      ):
        signals[value] = engine.smooth(
          _known(values, source, 'value'),
          stiffness: stiffness,
          damping: damping,
        );
      case SetCall<N>(:final value, :final n, :final jump):
        _known(values, value, 'value').set(n, jump: jump);
      case FlingCall<N>(
        :final value,
        :final speed,
        :final rate,
        :final points,
        :final snap,
        :final spring,
        :final restSpeed,
      ):
        _known(values, value, 'value').flingTo(
          points: points,
          snap: snap,
          speed: speed,
          rate: rate,
          spring: spring,
          restSpeed: restSpeed,
        );
      case PausableTimeCall<N>(:final value, :final running, :final rate):
        final created = engine.pausableTime(running: running, rate: rate);
        pausables[value] = created;
        signals[value] = created;
      case PauseCall<N>(:final value, :final running):
        final time = _known(pausables, value, 'pausable time');
        if (running) {
          time.resume();
        } else {
          time.pause();
        }
      case RateCall<N>(:final value, :final rate, :final ms):
        _known(pausables, value, 'pausable time').setRate(rate, ms: ms);
      case RewindCall<N>(:final to):
        engine.rewindTo(to);
      case ResumeCall<N>():
        engine.resume();
      case PolicyCall<N>(:final policy):
        engine.policy = policy;
      case CueCall<N>(:final name, :final at, :final run):
        engine.cue(
          name,
          at: at,
          run: run == null ? null : _known(runs, run, 'run'),
        );
    }
  }

  final frames = times.toSet();
  final all = {...times, for (final call in calls) call.time}.toList()..sort();
  var next = 0;
  for (final time in all) {
    if (frames.contains(time)) {
      if (time > clock.now()) clock.to(time);
    } else if (time > clock.now()) {
      clock.set(time);
    }
    while (next < calls.length) {
      final call = calls[next];
      if (call.time > time) break;
      try {
        apply(call);
      } on ReplayError {
        rethrow;
      } on Object {
        // The engine threw for this call when it was recorded too, and changed nothing.
      }
      next += 1;
    }
  }
}
