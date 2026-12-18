import '../moves/math/spring.dart';

const double _speedWindow = 100;

double? _sampleAt;

final class SmoothSegment {
  final double at;
  final double offset;
  final double speed;
  final double to;
  final double lands;
  const SmoothSegment(this.at, this.offset, this.speed, this.to, this.lands);
}

final class SetEntry {
  final double at;
  final double n;
  final bool jump;
  const SetEntry(this.at, this.n, this.jump);
}

/// A number the app sets or a number that springs after one: the state behind a [Signal].
sealed class ValueState {
  final int id;
  ValueState(this.id);
}

/// A number the app sets, kept as the times it was set at so a past time reads the number it had.
final class SetValueState extends ValueState {
  List<SetEntry> history;
  final List<SmoothValueState> smoothed = [];
  SetValueState(super.id, double initial)
    : history = [SetEntry(double.negativeInfinity, initial, false)];
}

/// From [at] on, a pausable time read [reading] ms and was [running] or paused.
final class TimeEntry {
  final double at;
  final double reading;
  final bool running;
  const TimeEntry(this.at, this.reading, this.running);
}

/// A time the app pauses and resumes: the ms that have passed while it ran, kept as the clock
/// times it was paused and resumed at so a past time reads what it read then.
final class PausableTimeState extends ValueState {
  List<TimeEntry> history;
  PausableTimeState(super.id, double at, bool running)
    : history = [TimeEntry(at, 0, running)];
}

/// What the pausable time [value] read at clock [time]: 0 before it was made.
double readingAt(PausableTimeState value, double time) {
  final history = value.history;
  for (var i = history.length - 1; i >= 0; i -= 1) {
    final entry = history[i];
    if (entry.at <= time) {
      return entry.running ? entry.reading + (time - entry.at) : entry.reading;
    }
  }
  return history[0].reading;
}

/// Whether the pausable time [value] was running at clock [time].
bool runningAt(PausableTimeState value, double time) {
  final history = value.history;
  for (var i = history.length - 1; i >= 0; i -= 1) {
    if (history[i].at <= time) return history[i].running;
  }
  return false;
}

/// Pauses or resumes [value] at [at], forgetting what no time from [keepFrom] on reads.
void setRunning(
  PausableTimeState value,
  double at,
  bool running,
  double keepFrom,
) {
  final reading = readingAt(value, at);
  if (value.history.length > 1 && value.history.last.at == at) {
    value.history.removeLast();
  }
  value.history.add(TimeEntry(at, reading, running));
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
  final state = spring(
    segment.offset,
    segment.speed,
    (time - segment.at) / 1000,
    value.options,
  );
  return (n: segment.to + state.offset, speed: state.speed);
}

/// The number the value had at [time].
double valueAt(ValueState value, double time) {
  switch (value) {
    case SetValueState(:final history):
      for (var i = history.length - 1; i >= 0; i -= 1) {
        if (history[i].at <= time) return history[i].n;
      }
      return history.isEmpty ? 0 : history[0].n;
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
      if (latest.jump || time - latest.at > _speedWindow) return 0;
      var start = 0;
      for (var i = latestIndex - 1; i >= 0; i -= 1) {
        if (history[i].jump) {
          start = i;
          break;
        }
      }
      final from = latest.at - _speedWindow;
      for (var i = start; i < latestIndex; i += 1) {
        final entry = history[i];
        if (entry.at.isFinite && entry.at >= from && entry.at < latest.at) {
          return ((latest.n - entry.n) / (latest.at - entry.at)) * 1000;
        }
      }
      return 0;
    case SmoothValueState():
      return _smoothStateAt(value, time).speed;
    case PausableTimeState():
      return runningAt(value, time) ? 1000 : 0;
  }
}

/// Whether the value is still changing by itself at [time]: a smoothed value that has not yet
/// landed, or a pausable time that runs. A set value is never settling.
bool settling(ValueState value, double time) {
  switch (value) {
    case SetValueState():
      return false;
    case SmoothValueState():
      return time < _smoothSegmentAt(value, time).lands;
    case PausableTimeState():
      return runningAt(value, time);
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
  if (value.segments.isNotEmpty && value.segments.last.at == at) {
    value.segments.removeLast();
  }
  if (jump) {
    value.segments.add(SmoothSegment(at, 0, 0, to, at));
  } else {
    final current = _smoothStateAt(value, at);
    final offset = current.n - to;
    final speed = current.speed;
    final lands = at + springLanding(offset, speed, value.options);
    value.segments.add(SmoothSegment(at, offset, speed, to, lands));
  }
  var first = 0;
  for (var i = 0; i < value.segments.length; i += 1) {
    if (value.segments[i].at < keepFrom) first = i;
  }
  if (first > 0) value.segments = value.segments.sublist(first);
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
  value.history.add(SetEntry(at, n, jump));
  var first = 0;
  for (var i = 0; i < value.history.length; i += 1) {
    final entry = value.history[i];
    if (entry.at < keepFrom) {
      if (entry.jump && entry.at >= at - _speedWindow) break;
      first = i;
    }
  }
  if (first > 0) value.history = value.history.sublist(first);
  for (final child in value.smoothed) {
    _setSmooth(child, at, n, keepFrom, jump);
  }
}
