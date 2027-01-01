import 'dart:math' as math;

import '../moves/math/decay.dart';
import '../moves/math/numbers.dart' show mix, rubberBand;
import '../moves/math/spring.dart';
import 'types.dart';

const double _speedWindow = 100;

double? _sampleAt;

/// Optional bounds and rubber-band resistance for a [SetValueState].
final class ValueBounds {
  /// Lower bound, or null when unbounded below.
  final double? min;

  /// Upper bound, or null when unbounded above.
  final double? max;

  /// Rubber-band softness beyond [min] or [max], or null for a hard clamp.
  final double? give;

  const ValueBounds._({this.min, this.max, this.give});

  /// Creates validated bounds, returning null when [min], [max] and [give] are all null.
  static ValueBounds? of({double? min, double? max, double? give}) {
    if (min == null && max == null && give == null) return null;
    if (give != null && min == null && max == null) {
      throw ArgumentError('gerak: value give requires min or max');
    }
    if (min != null && !min.isFinite) {
      throw RangeError.value(min, 'min', 'gerak: value min must be finite');
    }
    if (max != null && !max.isFinite) {
      throw RangeError.value(max, 'max', 'gerak: value max must be finite');
    }
    if (min != null && max != null && min > max) {
      throw RangeError('gerak: value min ($min) must be <= max ($max)');
    }
    if (give != null && !(give.isFinite && give > 0)) {
      throw RangeError.value(
        give,
        'give',
        'gerak: value give must be finite and above 0',
      );
    }
    return ValueBounds._(min: min, max: max, give: give);
  }

  /// Applies these bounds to [n], throwing a [RangeError] if [n] is not finite.
  double apply(double n) {
    if (!n.isFinite) {
      throw RangeError.value(n, 'n', 'gerak: value must be finite');
    }
    final lo = min;
    final hi = max;
    final g = give;
    if (lo != null && n < lo) {
      return g != null ? rubberBand(n, min: lo, max: hi ?? lo, give: g) : lo;
    }
    if (hi != null && n > hi) {
      return g != null ? rubberBand(n, min: lo ?? hi, max: hi, give: g) : hi;
    }
    return n;
  }
}

final class SmoothSegment {
  final double at;
  final double offset;
  final double speed;
  final double to;
  final double lands;

  /// The steps it follows a flinging source by, or null when it springs straight to [to].
  final List<FollowStep>? follow;

  const SmoothSegment(
    this.at,
    this.offset,
    this.speed,
    this.to,
    this.lands, [
    this.follow,
  ]);
}

/// From [at] on, a smoothed value springs after a source that reads [base] then and moves by
/// [slope] a second: [offset] and [speed] are what is left to settle around that line.
final class FollowStep {
  final double at;
  final double base;
  final double slope;
  final double offset;
  final double speed;
  const FollowStep(this.at, this.base, this.slope, this.offset, this.speed);
}

/// One history entry on a [SetValueState]: a manual set or an active fling.
sealed class ValueEntry {
  final double at;
  const ValueEntry(this.at);
}

/// A manually set value at [at].
final class ManualEntry extends ValueEntry {
  final double n;
  final bool jump;
  const ManualEntry(super.at, this.n, this.jump);
}

/// A fling started at [at] from [from] with velocity [speed], landing on [to] at [lands].
final class FlingEntry extends ValueEntry {
  final double from;
  final double speed;
  final double to;
  final double lands;
  final SpringOptions? spring;
  final double rate;
  final double restSpeed;

  const FlingEntry(
    super.at, {
    required this.from,
    required this.speed,
    required this.to,
    required this.lands,
    required this.spring,
    required this.rate,
    required this.restSpeed,
  });
}

/// A number the app sets or a number that springs after one: the state behind a [Signal].
sealed class ValueState {
  final int id;
  ValueState(this.id);
}

/// A number the app sets, kept as the times it was set at so a past time reads the number it had.
final class SetValueState extends ValueState {
  final ValueBounds? bounds;
  List<ValueEntry> history;
  final List<SmoothValueState> smoothed = [];
  SetValueState(super.id, double initial, {this.bounds})
    : history = [ManualEntry(double.negativeInfinity, initial, false)];
}

/// From [at] on, a pausable time reads [reading] ms and is [running] or paused. While it runs it
/// goes at [rate] at first, and over [ms] turns evenly to [toRate].
final class TimeEntry {
  final double at;
  final double reading;
  final bool running;

  /// Ms it passes for each ms of the clock at [at].
  final double rate;

  /// The rate it turns to over [ms], and keeps after.
  final double toRate;

  /// How long it takes to turn to [toRate], in clock ms; 0 when it is there.
  final double ms;

  const TimeEntry(
    this.at,
    this.reading,
    this.running, {
    this.rate = 1,
    double? toRate,
    this.ms = 0,
  }) : toRate = toRate ?? rate;

  double readingAt(double time) {
    if (!running) return reading;
    final since = time - at;
    if (ms <= 0) return reading + since * toRate;
    final turning = math.min(since, ms);
    return reading +
        rate * turning +
        (toRate - rate) * turning * turning / (2 * ms) +
        toRate * (since - turning);
  }

  /// The rate at [time], or while it is paused the rate it goes on at.
  double rateAt(double time) {
    if (ms <= 0) return toRate;
    if (!running) return rate;
    return mix(rate, toRate, math.min(1, (time - at) / ms));
  }

  /// What is left at [time] of turning to [toRate], in clock ms.
  double turningAt(double time) => running ? math.max(0, ms - (time - at)) : ms;
}

/// A time the app pauses and resumes: the ms that have passed while it ran, kept as the clock
/// times it was paused and resumed at so a past time reads what it read then.
final class PausableTimeState extends ValueState {
  List<TimeEntry> history;
  PausableTimeState(super.id, double at, bool running, [double rate = 1])
    : history = [TimeEntry(at, 0, running, rate: rate)];
}

/// The entry that says what [value] read at [time], or null before it was made.
TimeEntry? _timeEntryAt(PausableTimeState value, double time) {
  final history = value.history;
  for (var i = history.length - 1; i >= 0; i -= 1) {
    if (history[i].at <= time) return history[i];
  }
  return null;
}

/// What the pausable time [value] read at clock [time]: 0 before it was made.
double readingAt(PausableTimeState value, double time) =>
    _timeEntryAt(value, time)?.readingAt(time) ?? value.history[0].reading;

/// Whether the pausable time [value] was running at clock [time].
bool runningAt(PausableTimeState value, double time) =>
    _timeEntryAt(value, time)?.running ?? false;

/// The ms [value] passes for each ms of the clock at [time]; while it is paused, the rate it goes
/// on at.
double rateAt(PausableTimeState value, double time) =>
    (_timeEntryAt(value, time) ?? value.history[0]).rateAt(time);

/// Pauses or resumes [value] at [at], forgetting what no time from [keepFrom] on reads.
void setRunning(
  PausableTimeState value,
  double at,
  bool running,
  double keepFrom,
) {
  final entry = value.history.last;
  _addTimeEntry(
    value,
    TimeEntry(
      at,
      entry.readingAt(at),
      running,
      rate: entry.rateAt(at),
      toRate: entry.toRate,
      ms: entry.turningAt(at),
    ),
    keepFrom,
  );
}

/// Turns [value]'s rate to [rate] over [ms] from [at] on, forgetting what no time from [keepFrom]
/// on reads.
void setRate(
  PausableTimeState value,
  double at,
  double rate,
  double ms,
  double keepFrom,
) {
  final entry = value.history.last;
  _addTimeEntry(
    value,
    TimeEntry(
      at,
      entry.readingAt(at),
      entry.running,
      rate: ms > 0 ? entry.rateAt(at) : rate,
      toRate: rate,
      ms: ms,
    ),
    keepFrom,
  );
}

void _addTimeEntry(PausableTimeState value, TimeEntry entry, double keepFrom) {
  if (value.history.length > 1 && value.history.last.at == entry.at) {
    value.history.removeLast();
  }
  value.history.add(entry);
  // The last entry before keepFrom still says what times from keepFrom read.
  var first = 0;
  for (var i = 0; i < value.history.length; i += 1) {
    if (value.history[i].at <= keepFrom) first = i;
  }
  if (first > 0) value.history = value.history.sublist(first);
}

/// A read-only number that springs after its source value's sets.
final class SmoothValueState extends ValueState {
  final SetValueState source;
  final SpringOptions options;
  List<SmoothSegment> segments;

  SmoothValueState(super.id, this.source, double at, this.options)
    : segments = [
        SmoothSegment(
          double.negativeInfinity,
          0,
          0,
          valueAt(source, at),
          double.negativeInfinity,
        ),
      ] {
    source.smoothed.add(this);
    if (_setEntryAt(source.history, at) case final FlingEntry fling
        when at < fling.lands) {
      _followFling(this, fling, at, at);
    }
  }
}

SmoothSegment _smoothSegmentAt(SmoothValueState value, double time) {
  for (var i = value.segments.length - 1; i >= 0; i -= 1) {
    final entry = value.segments[i];
    if (entry.at <= time) return entry;
  }
  if (value.segments.isNotEmpty) return value.segments[0];
  return const SmoothSegment(
    double.negativeInfinity,
    0,
    0,
    0,
    double.negativeInfinity,
  );
}

({double n, double speed}) _smoothStateAt(SmoothValueState value, double time) {
  final segment = _smoothSegmentAt(value, time);
  if (time >= segment.lands) return (n: segment.to, speed: 0);
  if (segment.follow case final steps?) {
    return _followStateAt(steps, time, value.options);
  }
  final state = spring(
    segment.offset,
    segment.speed,
    (time - segment.at) / 1000,
    value.options,
  );
  return (n: segment.to + state.offset, speed: state.speed);
}

/// How far a spring trails a source that moves by [slope] a second, once it has settled.
double _lagBehind(double slope, SpringOptions options) =>
    options.damping * slope / options.stiffness;

({double n, double speed}) _followStateAt(
  List<FollowStep> steps,
  double time,
  SpringOptions options,
) {
  var low = 0;
  var high = steps.length - 1;
  while (low < high) {
    final mid = (low + high + 1) >> 1;
    if (steps[mid].at <= time) {
      low = mid;
    } else {
      high = mid - 1;
    }
  }
  final step = steps[low];
  final seconds = math.max(0.0, time - step.at) / 1000;
  final state = spring(step.offset, step.speed, seconds, options);
  return (
    n:
        step.base +
        step.slope * seconds -
        _lagBehind(step.slope, options) +
        state.offset,
    speed: step.slope + state.speed,
  );
}

ValueEntry _setEntryAt(List<ValueEntry> history, double time) {
  for (var i = history.length - 1; i >= 0; i -= 1) {
    if (history[i].at <= time) return history[i];
  }
  return history.isEmpty
      ? const ManualEntry(double.negativeInfinity, 0, false)
      : history[0];
}

double _flingValueAt(FlingEntry entry, double time) {
  if (time >= entry.lands) return entry.to;
  final dt = time - entry.at;
  if (dt <= 0) return entry.from;
  final options = entry.spring;
  if (options != null) {
    return entry.to +
        spring(entry.from - entry.to, entry.speed, dt / 1000, options).offset;
  }
  return decayPosition(
    from: entry.from,
    speed: entry.speed,
    ms: dt,
    rate: entry.rate,
  );
}

double _flingSpeedAt(FlingEntry entry, double time) {
  if (time >= entry.lands) return 0;
  final dt = time - entry.at;
  if (dt <= 0) return entry.speed;
  final options = entry.spring;
  if (options != null) {
    return spring(entry.from - entry.to, entry.speed, dt / 1000, options).speed;
  }
  return decaySpeed(speed: entry.speed, ms: dt, rate: entry.rate);
}

/// The number the value had at [time].
double valueAt(ValueState value, double time) {
  switch (value) {
    case SetValueState(:final history):
      return switch (_setEntryAt(history, time)) {
        ManualEntry(:final n) => n,
        final FlingEntry entry => _flingValueAt(entry, time),
      };
    case SmoothValueState():
      return _smoothStateAt(value, time).n;
    case PausableTimeState():
      return readingAt(value, time);
  }
}

/// Rate of change in units per second at [time].
double speedAt(ValueState value, double time) {
  switch (value) {
    case SetValueState(:final history):
      var latestIndex = -1;
      for (var i = history.length - 1; i >= 0; i -= 1) {
        final entry = history[i];
        if (entry.at.isFinite && entry.at <= time) {
          latestIndex = i;
          break;
        }
      }
      if (latestIndex < 0) return 0;
      final latest = history[latestIndex];
      switch (latest) {
        case FlingEntry():
          return _flingSpeedAt(latest, time);
        case ManualEntry():
          if (latest.jump || time - latest.at > _speedWindow) return 0;
          var start = 0;
          for (var i = latestIndex - 1; i >= 0; i -= 1) {
            final prev = history[i];
            switch (prev) {
              case FlingEntry():
                start = i + 1;
              case ManualEntry(:final jump):
                if (jump) {
                  start = i;
                } else {
                  continue;
                }
            }
            break;
          }
          final from = latest.at - _speedWindow;
          for (var i = start; i < latestIndex; i += 1) {
            final entry = history[i];
            switch (entry) {
              case FlingEntry():
                continue;
              case ManualEntry():
                if (entry.at.isFinite &&
                    entry.at >= from &&
                    entry.at < latest.at) {
                  return ((latest.n - entry.n) / (latest.at - entry.at)) * 1000;
                }
            }
          }
          return 0;
      }
    case SmoothValueState():
      return _smoothStateAt(value, time).speed;
    case PausableTimeState():
      return runningAt(value, time) ? 1000 * rateAt(value, time) : 0;
  }
}

/// Whether the value is still changing by itself at [time]: an active fling, a smoothed value that
/// has not yet landed, or a pausable time that runs.
bool settling(ValueState value, double time) {
  switch (value) {
    case SetValueState(:final history):
      return switch (_setEntryAt(history, time)) {
        ManualEntry() => false,
        FlingEntry(:final lands) => time < lands,
      };
    case SmoothValueState():
      return time < _smoothSegmentAt(value, time).lands;
    case PausableTimeState():
      return runningAt(value, time);
  }
}

/// The current [ValueMotionState] of [value] at clock [time].
ValueMotionState motionStateAt(ValueState value, double time) {
  switch (value) {
    case SetValueState(:final history):
      return switch (_setEntryAt(history, time)) {
        ManualEntry() => const ManualValue(),
        FlingEntry(:final at, :final to, :final lands) =>
          time < lands
              ? FlingValue(at: at, to: to, lands: lands)
              : const ManualValue(),
      };
    case SmoothValueState():
      final seg = _smoothSegmentAt(value, time);
      return SmoothValue(to: seg.to, lands: seg.lands);
    case PausableTimeState():
      return const ManualValue();
  }
}

/// Runs [work] with the start-sample time set to [at], restoring the outer one afterwards.
T withSample<T>(double? at, T Function() work) {
  final previous = _sampleAt;
  _sampleAt = at;
  try {
    return work();
  } finally {
    _sampleAt = previous;
  }
}

/// Reads the value at [time], or the linearised sample at `at - 1` while learning a segment's start.
double readValue(ValueState value, double time) {
  final at = _sampleAt;
  if (at != null && time == at - 1) {
    return valueAt(value, at) - speedAt(value, at) / 1000;
  }
  return valueAt(value, time);
}

/// Forgets what happened to [value] after [time], as if it had not.
void forgetValueAfter(ValueState value, double time) {
  switch (value) {
    case SetValueState():
      value.history = _until(value.history, (entry) => entry.at <= time);
    case SmoothValueState():
      value.segments = _until(value.segments, (entry) => entry.at <= time);
    case PausableTimeState(:final history):
      final kept = _until(history, (entry) => entry.at <= time);
      // One made after it begins at it instead.
      final first = history.first;
      value.history = kept.first.at <= time
          ? kept
          : [TimeEntry(time, 0, first.running, rate: first.toRate)];
  }
}

/// The entries that pass [holds], or the first when none does.
List<E> _until<E>(List<E> entries, bool Function(E entry) holds) {
  final kept = entries.where(holds).toList();
  return kept.isEmpty ? [entries.first] : kept;
}

({PausableTimeState value, double reading})? _readingSample;

/// Runs [work] with the pausable time [value] reading [reading], restoring what it read afterwards.
T withReading<T>(PausableTimeState? value, double reading, T Function() work) {
  final previous = _readingSample;
  _readingSample = value == null ? null : (value: value, reading: reading);
  try {
    return work();
  } finally {
    _readingSample = previous;
  }
}

/// What [withReading] has [value] read, or null outside it.
double? sampledReading(PausableTimeState value) {
  final sample = _readingSample;
  return sample != null && identical(sample.value, value)
      ? sample.reading
      : null;
}

/// The time an `ended` check on a value run compares against `endedAt`.
double sampleTime(double time) {
  final at = _sampleAt;
  return at != null && time == at - 1 ? at : time;
}

void _setSmooth(
  SmoothValueState value,
  double at,
  double to,
  double keepFrom,
  bool jump,
) {
  final current = _takeOver(value, at);
  if (jump) {
    _addSmoothSegment(value, SmoothSegment(at, 0, 0, to, at), keepFrom);
    return;
  }
  final offset = current.n - to;
  final speed = current.speed;
  final lands = at + springLanding(offset, speed, value.options);
  _addSmoothSegment(
    value,
    SmoothSegment(at, offset, speed, to, lands),
    keepFrom,
  );
}

/// Drops the segment made at [at], if any, so another one at that time takes its place, and returns
/// where that one sets off from: where the dropped one jumped to, else where the value was.
({double n, double speed}) _takeOver(SmoothValueState value, double at) {
  final last = value.segments.lastOrNull;
  if (last == null || last.at != at) return _smoothStateAt(value, at);
  value.segments.removeLast();
  final jumped = last.lands == at;
  return jumped ? (n: last.to, speed: 0) : _smoothStateAt(value, at);
}

/// Adds [segment] and forgets those before [keepFrom].
void _addSmoothSegment(
  SmoothValueState value,
  SmoothSegment segment,
  double keepFrom,
) {
  value.segments.add(segment);
  var first = 0;
  for (var i = 0; i < value.segments.length; i += 1) {
    if (value.segments[i].at < keepFrom) first = i;
  }
  if (first > 0) value.segments = value.segments.sublist(first);
}

/// How long each straight piece of a fling is that a smoothed value follows, in ms.
const _followStepMs = 16.0;

/// Makes [value] spring after [fling]'s path from [at] on, then settle where the fling lands.
///
/// The path is cut into straight pieces, each with an exact spring response, so a past or future
/// time still reads the same number whatever frames were drawn.
void _followFling(
  SmoothValueState value,
  FlingEntry fling,
  double at,
  double keepFrom,
) {
  final options = value.options;
  var (:n, :speed) = _takeOver(value, at);
  final steps = <FollowStep>[];
  final count = math.max(1, ((fling.lands - at) / _followStepMs).ceil());
  var from = at;
  var base = _flingValueAt(fling, at);
  for (var i = 1; i <= count; i += 1) {
    final until = i == count ? fling.lands : at + i * _followStepMs;
    final next = _flingValueAt(fling, until);
    final slope = (next - base) / (until - from) * 1000;
    steps.add(
      FollowStep(
        from,
        base,
        slope,
        n - base + _lagBehind(slope, options),
        speed - slope,
      ),
    );
    (:n, :speed) = _followStateAt([steps.last], until, options);
    from = until;
    base = next;
  }
  final offset = n - fling.to;
  steps.add(FollowStep(fling.lands, fling.to, 0, offset, speed));
  final lands = fling.lands + springLanding(offset, speed, options);
  _addSmoothSegment(
    value,
    SmoothSegment(at, 0, 0, fling.to, lands, steps),
    keepFrom,
  );
}

void _pruneSetHistory(SetValueState value, double at, double keepFrom) {
  var first = 0;
  for (var i = 0; i < value.history.length; i += 1) {
    final entry = value.history[i];
    if (entry.at < keepFrom) {
      final isRecentJump = switch (entry) {
        ManualEntry(:final jump) => jump && entry.at >= at - _speedWindow,
        FlingEntry() => false,
      };
      if (isRecentJump) break;
      first = i;
    }
  }
  if (first > 0) value.history = value.history.sublist(first);
}

/// Sets the value at [at] and updates its smoothed values, forgetting history before [keepFrom].
void setValue(
  SetValueState value,
  double at,
  double n,
  double keepFrom, [
  bool jump = false,
]) {
  if (value.history.isNotEmpty && value.history.last.at == at) {
    value.history.removeLast();
  }
  value.history.add(ManualEntry(at, n, jump));
  _pruneSetHistory(value, at, keepFrom);
  for (final child in value.smoothed) {
    _setSmooth(child, at, n, keepFrom, jump);
  }
}

/// Validates static parameters to [Value.flingTo].
void validateFling({
  List<double>? points,
  double Function(double projected)? snap,
  double? speed,
  required double rate,
  SpringOptions? spring,
  required double restSpeed,
}) {
  if (points != null && snap != null) {
    throw ArgumentError('gerak: flingTo takes points or snap, not both');
  }
  if (!(rate.isFinite && rate > 0 && rate < 1)) {
    throw RangeError.value(
      rate,
      'rate',
      'gerak: flingTo rate must be finite and strictly between 0 and 1',
    );
  }
  if (!(restSpeed.isFinite && restSpeed > 0)) {
    throw RangeError.value(
      restSpeed,
      'restSpeed',
      'gerak: flingTo restSpeed must be finite and above 0',
    );
  }
  if (speed != null && !speed.isFinite) {
    throw RangeError.value(
      speed,
      'speed',
      'gerak: flingTo speed must be finite',
    );
  }
  if (spring != null &&
      !(spring.stiffness.isFinite &&
          spring.stiffness > 0 &&
          spring.damping.isFinite &&
          spring.damping > 0)) {
    throw RangeError(
      'gerak: flingTo spring stiffness and damping must be finite and above 0',
    );
  }
}

/// Starts a fling on [state] at [at], updating history and smoothed followers.
///
/// Returns the target [to], whether reduced motion caused a [cut], and whether the fling remains
/// [active] past [at].
({double to, bool cut, bool active}) flingValue(
  SetValueState state,
  double at,
  double keepFrom, {
  List<double>? points,
  double Function(double projected)? snap,
  double? speed,
  double rate = decayRateNormal,
  SpringOptions? spring,
  double restSpeed = decayRestSpeed,
  bool calm = false,
}) {
  validateFling(
    points: points,
    snap: snap,
    speed: speed,
    rate: rate,
    spring: spring,
    restSpeed: restSpeed,
  );
  final from = valueAt(state, at);
  final v0 = speed ?? speedAt(state, at);
  final projected = projectedEnd(from: from, speed: v0, rate: rate);

  final double target;
  final SpringOptions? springOpt;
  var duration = 0.0;

  if (points != null) {
    target = nearestPoint(projected, points);
    springOpt = spring ?? const SpringOptions();
  } else if (snap != null) {
    final chosen = snap(projected);
    if (!chosen.isFinite) {
      throw RangeError.value(
        chosen,
        'snap',
        'gerak: flingTo snap must return a finite number',
      );
    }
    target = chosen;
    springOpt = spring ?? const SpringOptions();
  } else {
    final bounds = state.bounds;
    final lo = bounds?.min;
    final hi = bounds?.max;
    if (lo != null && projected < lo) {
      target = lo;
      springOpt = spring ?? const SpringOptions();
    } else if (hi != null && projected > hi) {
      target = hi;
      springOpt = spring ?? const SpringOptions();
    } else {
      final d = decayDuration(v0, rate: rate, restSpeed: restSpeed);
      final decayTarget = decayPosition(
        from: from,
        speed: v0,
        ms: d,
        rate: rate,
      );
      if (lo != null && decayTarget < lo) {
        target = lo;
        springOpt = spring ?? const SpringOptions();
      } else if (hi != null && decayTarget > hi) {
        target = hi;
        springOpt = spring ?? const SpringOptions();
      } else {
        target = decayTarget;
        springOpt = null;
        duration = d;
      }
    }
  }

  if (state.history.isNotEmpty && state.history.last.at == at) {
    state.history.removeLast();
  }

  if (calm) {
    if (springOpt != null) {
      state.history.add(ManualEntry(at, target, true));
      _pruneSetHistory(state, at, keepFrom);
      for (final child in state.smoothed) {
        _setSmooth(child, at, target, keepFrom, true);
      }
      return (to: target, cut: (target - from).abs() > 1e-9, active: false);
    }
    state.history.add(ManualEntry(at, from, false));
    _pruneSetHistory(state, at, keepFrom);
    for (final child in state.smoothed) {
      _setSmooth(child, at, from, keepFrom, false);
    }
    return (to: from, cut: false, active: false);
  }

  final lands = springOpt != null
      ? at + springLanding(from - target, v0, springOpt)
      : at + duration;
  final fling = FlingEntry(
    at,
    from: from,
    speed: v0,
    to: target,
    lands: lands,
    spring: springOpt,
    rate: rate,
    restSpeed: restSpeed,
  );
  state.history.add(fling);
  _pruneSetHistory(state, at, keepFrom);
  for (final child in state.smoothed) {
    if (lands > at) {
      _followFling(child, fling, at, keepFrom);
    } else {
      _setSmooth(child, at, target, keepFrom, false);
    }
  }
  return (to: target, cut: false, active: lands > at);
}
