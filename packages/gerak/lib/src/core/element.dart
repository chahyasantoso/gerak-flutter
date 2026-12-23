import 'dart:math' as math;

import 'compose.dart';
import 'envelope.dart';
import 'types.dart';
import 'value.dart';

typedef Step = Pose? Function(double t, Start start);

/// What a move segment learns at its start: the start it gets, and the properties it returns.
final class Learned {
  final Start start;
  final Set<String> props;
  Pose? rest;

  /// The latest run time at which the move was seen returning a pose.
  double seen;

  /// What earlier segments of the run wrote that this one does not, held where it was at the change.
  final Pose held;

  /// For a run on a value, the time of the set that made the move return null.
  double? endedAt;

  /// Whether learning this segment under reduced motion snapped its pose at `t = 0`.
  bool calmCut;

  /// Every property the move has returned, kept only where asserts run, to tell when it leaves one
  /// out.
  Set<String>? debugKeys;

  Learned({
    required this.start,
    required this.props,
    required this.held,
    required this.rest,
    required this.endedAt,
    required this.seen,
    this.calmCut = false,
  });
}

sealed class LaneWeight {
  const LaneWeight();
}

final class FixedLaneWeight extends LaneWeight {
  final double n;
  const FixedLaneWeight(this.n);
}

final class ValueLaneWeight extends LaneWeight {
  final ValueState value;
  const ValueLaneWeight(this.value);
}

sealed class Segment {
  final double from;
  Segment(this.from);
}

final class MoveSegment extends Segment {
  final Step step;
  final MoveTiming? Function(Start start)? timing;
  Learned? learned;

  /// On a pausable time, what it read at [from], once the engine has fixed it: the time may
  /// forget so far back.
  double? base;

  /// Whether the segment only goes on with the one before it, under another motion policy.
  final bool policyOnly;
  MoveSegment(super.from, this.step, {this.timing, this.policyOnly = false});
}

final class StopSegment extends Segment {
  Pose? frozen;
  StopSegment(super.from);
}

final class RunState<N> {
  final int id;
  final int seq;
  final LaneState<N> lane;

  /// The move's name, or "anonymous".
  final String move;
  final double startAt;
  final ValueState? time;
  List<Segment> segments = [];

  /// Properties claimed by segments that were folded away.
  final Set<String> claimed = {};
  bool dropped = false;
  double? lastEvalTime;
  int lastEvalSegment = -1;
  bool lastEvalMoving = false;

  RunState({
    required this.id,
    required this.seq,
    required this.lane,
    required this.move,
    required this.startAt,
    required this.time,
  });
}

final class LaneState<N> {
  final String name;
  LaneMode mode;
  double order;
  final int index;
  LaneWeight weight;
  final List<RunState<N>> runs = [];
  List<FadeEvent> events = [];
  double epoch = double.negativeInfinity;

  LaneState(this.name, this.mode, this.order, this.index, this.weight);
}

final class ElementState<N> {
  final int id;
  final N node;
  final Pose rest;
  final List<LaneState<N>> lanes;
  final LaneState<N> exit;
  double? removeAt;
  Pose? written;
  bool drawn = false;
  bool awake = true;
  bool calm;
  bool notifiedLeaving = false;

  /// Told where asserts run when a run's move leaves out [keys] it returned before.
  void Function(RunState<N> run, Set<String> keys, {required bool calm})?
  debugOnDroppedKeys;
  List<LaneState<N>>? orderedLanes;

  ElementState({
    required this.id,
    required this.node,
    required this.rest,
    required this.lanes,
    required this.exit,
    this.calm = false,
  });
}

/// The lanes from the lowest order up, ties in the order they were declared, the exit lane last.
List<LaneState<N>> lanesInOrder<N>(ElementState<N> element) {
  final cached = element.orderedLanes;
  if (cached != null) return cached;
  if (element.lanes.length <= 1) {
    return element.orderedLanes = [...element.lanes, element.exit];
  }
  final sorted = [...element.lanes]
    ..sort((a, b) {
      final byOrder = a.order.compareTo(b.order);
      return byOrder != 0 ? byOrder : a.index.compareTo(b.index);
    });
  return element.orderedLanes = [...sorted, element.exit];
}

/// Inserts a run, keeping the lane's runs ordered by start time and then by when they were made.
void insertRun<N>(LaneState<N> lane, RunState<N> run) {
  var i = lane.runs.length;
  while (i > 0) {
    if (lane.runs[i - 1].startAt <= run.startAt) break;
    i -= 1;
  }
  lane.runs.insert(i, run);
}

double _weightAt<N>(LaneState<N> lane, double time) {
  switch (lane.weight) {
    case FixedLaneWeight(:final n):
      return math.min(1, math.max(0, n));
    case ValueLaneWeight(:final value):
      return math.min(1, math.max(0, readValue(value, time)));
  }
}

/// The element's pose at [time]: every lane below [stop] composed over the rest pose.
Pose compose<N>(ElementState<N> element, double time, [LaneState<N>? stop]) {
  // The first lane applied copies the rest pose and the lanes after it write into that copy, so
  // composing makes one new pose however many lanes apply.
  var pose = element.rest;
  var owned = false;
  for (final lane in lanesInOrder(element)) {
    if (identical(lane, stop)) break;
    // A lane with no runs has no pose of its own.
    if (lane.runs.isEmpty) continue;
    // A lane with no releases or starts to fade is at its whole weight and its own epoch.
    var fade = 1.0;
    var epoch = lane.epoch;
    if (lane.events.isNotEmpty) {
      final envelope = envelopeAt(lane.events, time, lane.epoch);
      fade = envelope.weight;
      epoch = envelope.epoch;
    }
    final own = lanePose(element, lane, time, null, epoch);
    if (own.isEmpty) continue;
    final weight = _weightAt(lane, time) * fade;
    if (owned) {
      applyLaneInto(pose, own, lane.mode, weight);
    } else {
      pose = applyLane(pose, own, lane.mode, weight);
      owned = true;
    }
  }
  return owned ? pose : Pose.of(pose);
}

/// The pose of a lane or run with nothing to say; poses are read, never changed.
const Pose _none = {};

final class LaneCut<N> {
  final RunState<N> run;
  final int before;
  const LaneCut(this.run, this.before);
}

/// A lane's own pose at [time]: for each property, the latest run that has claimed it. With a cut,
/// only the runs before the cut's run and that run's segments before `before` count.
Pose lanePose<N>(
  ElementState<N> element,
  LaneState<N> lane,
  double time, [
  LaneCut<N>? cut,
  double? epochGiven,
]) {
  final epoch = epochGiven ?? envelopeAt(lane.events, time, lane.epoch).epoch;
  // Most lanes have one run going: its own pose is the lane's, and nothing below needs its claims.
  // That case is found without building a list, since lanes are posed many times a frame.
  RunState<N>? only;
  var onlyLimit = 0;
  var count = 0;
  for (final run in lane.runs) {
    final cutBefore = cut != null && identical(run, cut.run)
        ? cut.before
        : null;
    if (run.startAt <= time && run.startAt >= epoch) {
      only = run;
      onlyLimit = cutBefore ?? run.segments.length;
      count += 1;
    }
    if (cutBefore != null || count > 1) break;
  }
  if (count == 1) return runPose(element, only!, time, onlyLimit) ?? _none;
  if (count == 0) return _none;
  final counted = <(RunState<N>, int)>[];
  for (final run in lane.runs) {
    if (cut != null && identical(run, cut.run)) {
      if (run.startAt <= time && run.startAt >= epoch) {
        counted.add((run, cut.before));
      }
      break;
    }
    if (run.startAt > time || run.startAt < epoch) continue;
    counted.add((run, run.segments.length));
  }
  final claimed = <String>{};
  final Pose pose = {};
  for (var i = counted.length - 1; i >= 0; i -= 1) {
    final (run, limit) = counted[i];
    final own = runPose(element, run, time, limit);
    if (own != null) {
      for (final MapEntry(key: name, :value) in own.entries) {
        if (!claimed.contains(name)) pose[name] = value;
      }
    }
    // The earliest run's claims would only hide what is under it, and there is nothing.
    if (i > 0) claimed.addAll(claims(element, run, time, limit));
  }
  return pose;
}

/// Every property the run has returned by [time], in segments before [limit].
Set<String> claims<N>(
  ElementState<N> element,
  RunState<N> run,
  double time, [
  int? limit,
]) {
  final last = limit ?? run.segments.length;
  final names = {...run.claimed};
  for (var i = 0; i < run.segments.length; i += 1) {
    final segment = run.segments[i];
    if (i >= last || segment.from > time) continue;
    switch (segment) {
      case MoveSegment():
        names.addAll(learn(element, run, i).props);
      case StopSegment():
        break;
    }
  }
  return names;
}

/// The move's own time at clock [time]: since the segment began, on the clock or, for a run on a
/// pausable time, on that time.
double _moveTime<N>(RunState<N> run, MoveSegment segment, double time) {
  final on = run.time;
  if (on is! PausableTimeState) return time - segment.from;
  return readingAt(on, time) - (segment.base ?? readingAt(on, segment.from));
}

/// Fixes what [value] read at the start of each started segment of [element]'s runs on it, before
/// it forgets the times they began at.
void fixBases<N>(ElementState<N> element, PausableTimeState value, double now) {
  for (final lane in lanesInOrder(element)) {
    for (final run in lane.runs) {
      if (!identical(run.time, value)) continue;
      for (final segment in run.segments) {
        if (segment is MoveSegment && segment.from <= now) {
          segment.base ??= readingAt(value, segment.from);
        }
      }
    }
  }
}

int _segmentAt<N>(RunState<N> run, double time, int limit) {
  for (var i = math.min(limit, run.segments.length) - 1; i >= 0; i -= 1) {
    if (run.segments[i].from <= time) return i;
  }
  return -1;
}

/// Whether [run]'s active segment at [time] is a [StopSegment].
bool isRunStopped<N>(RunState<N> run, double time) {
  final i = _segmentAt(run, time, run.segments.length);
  return i >= 0 && run.segments[i] is StopSegment;
}

/// Snapshots of [element]'s lanes in stacking order at [time], including the exit lane when active.
List<LaneInfo> inspectLanes<N>(ElementState<N> element, double time) {
  final out = <LaneInfo>[];
  for (final lane in lanesInOrder(element)) {
    final isExit = identical(lane, element.exit);
    var fade = 1.0;
    var epoch = lane.epoch;
    if (lane.events.isNotEmpty) {
      final envelope = envelopeAt(lane.events, time, lane.epoch);
      fade = envelope.weight;
      epoch = envelope.epoch;
    }
    final own = lane.runs.isEmpty
        ? _none
        : lanePose(element, lane, time, null, epoch);
    if (isExit && lane.runs.isEmpty && own.isEmpty) continue;
    final weight = math.min(1.0, math.max(0.0, _weightAt(lane, time) * fade));
    out.add(
      LaneInfo(
        name: lane.name,
        mode: lane.mode,
        order: lane.order,
        weight: weight,
        pose: Pose.of(own),
      ),
    );
  }
  return out;
}

/// Approximate velocity of each property of [element] at [time], in units per second.
///
/// Falls back to a forward 1 ms difference or `0.0` if sampling before [time] hits the engine
/// horizon.
Pose elementSpeeds<N>(ElementState<N> element, double time) {
  final Pose cur;
  try {
    cur = compose(element, time);
  } on RangeError {
    final fallback = element.written ?? element.rest;
    return {for (final key in fallback.keys) key: 0.0};
  }
  try {
    final prev = withSample(time, () => compose(element, time - 1));
    return {
      for (final MapEntry(:key, :value) in cur.entries)
        key: (value - (prev[key] ?? identity(key))) * 1000,
    };
  } on RangeError {
    try {
      final next = withSample(time, () => compose(element, time + 1));
      return {
        for (final MapEntry(:key, :value) in cur.entries)
          key: ((next[key] ?? identity(key)) - value) * 1000,
      };
    } on RangeError {
      return {for (final key in cur.keys) key: 0.0};
    }
  }
}

/// The run's own pose at [time] from its segments before [limit], or null before it starts.
Pose? runPose<N>(
  ElementState<N> element,
  RunState<N> run,
  double time, [
  int? limit,
]) {
  final i = _segmentAt(run, time, limit ?? run.segments.length);
  if (i < 0) return null;
  final segment = run.segments[i];
  switch (segment) {
    case StopSegment():
      return segment.frozen ??= runPose(element, run, segment.from, i) ?? {};
    case MoveSegment():
      final learned = learn(element, run, i);
      // A pausable time is a clock of the run's own, not a number the move maps.
      final on = run.time;
      final timed = on == null || on is PausableTimeState;
      final (pose, isMoving) = _movePose(
        segment.step,
        learned,
        timed ? null : on,
        _moveTime(run, segment, time),
        time,
      );
      assert(!isMoving || _debugCheckKeys(element, run, learned, pose));
      if (timed &&
          !identical(run.lane, element.exit) &&
          (limit == null || limit == run.segments.length)) {
        run.lastEvalTime = time;
        run.lastEvalSegment = i;
        run.lastEvalMoving = isMoving;
      }
      // Poses are read, never changed, so one with nothing held over is passed on as it is.
      final held = learned.held;
      return held.isEmpty ? pose : {...held, ...pose};
  }
}

/// Tells the element when [pose] leaves out a property the move returned before. Always true, for
/// an assert.
bool _debugCheckKeys<N>(
  ElementState<N> element,
  RunState<N> run,
  Learned learned,
  Pose pose,
) {
  final known = learned.debugKeys ??= {...learned.props};
  Set<String>? dropped;
  for (final name in known) {
    if (!pose.containsKey(name)) (dropped ??= {}).add(name);
  }
  known.addAll(pose.keys);
  if (dropped != null) {
    // Told once: from here on the move is held to what it still returns.
    known.removeAll(dropped);
    element.debugOnDroppedKeys?.call(run, dropped, calm: learned.start.calm);
  }
  return true;
}

(Pose, bool) _movePose(
  Step step,
  Learned learned,
  ValueState? value,
  double t,
  double time,
) {
  if (value == null) {
    final pose = step(t, learned.start);
    if (pose == null) return (_restOf(step, learned, t), false);
    if (t > learned.seen) learned.seen = t;
    return (pose, true);
  }
  if (!_ended(learned, time)) {
    final pose = step(readValue(value, time), learned.start);
    if (pose != null) return (pose, true);
  }
  return (learned.rest ?? _pick(learned.start.pose, learned.props), false);
}

/// Whether the run's segment at [time] is still moving: started, on the clock or on a running
/// pausable time and not yet null, or on a smoothed value that has not yet landed.
bool moving<N>(ElementState<N> element, RunState<N> run, double time) {
  final i = _segmentAt(run, time, run.segments.length);
  if (i < 0) return false;
  final segment = run.segments[i];
  switch (segment) {
    case StopSegment():
      return false;
    case MoveSegment():
      final on = run.time;
      if (on is PausableTimeState) {
        if (!runningAt(on, time)) return false;
      } else if (on != null) {
        return settling(on, time);
      }
      if (run.lastEvalTime == time && run.lastEvalSegment == i) {
        return run.lastEvalMoving;
      }
      final learned = learn(element, run, i);
      return segment.step(_moveTime(run, segment, time), learned.start) != null;
  }
}

/// Where the run is at clock [time]: before its start, moving, past the null of its move, or stopped.
RunStatus runStatus<N>(ElementState<N> element, RunState<N> run, double time) {
  final i = _segmentAt(run, time, run.segments.length);
  if (i < 0) return RunStatus.waiting;
  final segment = run.segments[i];
  switch (segment) {
    case StopSegment():
      return RunStatus.stopped;
    case MoveSegment():
      final learned = learn(element, run, i);
      final on = run.time;
      if (on != null && on is! PausableTimeState) {
        return _ended(learned, time) ? RunStatus.ended : RunStatus.running;
      }
      return segment.step(_moveTime(run, segment, time), learned.start) == null
          ? RunStatus.ended
          : RunStatus.running;
  }
}

bool _ended(Learned learned, double time) {
  final endedAt = learned.endedAt;
  return endedAt != null && sampleTime(time) >= endedAt;
}

/// Marks each run on [value] whose move returns null for the number set at [at] as ended there,
/// resting at the pose it had for [before], the number the value had until then.
void endValueRuns<N>(
  ElementState<N> element,
  ValueState value,
  double at,
  double before,
) {
  for (final lane in lanesInOrder(element)) {
    for (final run in lane.runs) {
      if (!identical(run.time, value)) continue;
      final i = _segmentAt(run, at, run.segments.length);
      if (i < 0) continue;
      final segment = run.segments[i];
      switch (segment) {
        case StopSegment():
          break;
        case MoveSegment():
          final learned = learn(element, run, i);
          if (learned.endedAt != null) break;
          if (segment.step(valueAt(value, at), learned.start) != null) break;
          learned.endedAt = at;
          learned.rest =
              segment.step(before, learned.start) ??
              _pick(learned.start.pose, learned.props);
      }
    }
  }
}

/// The pose at the last whole ms of the move's time at which it returned one; [t] is a time it returned
/// null. The search starts from the last whole ms at or before a time it was seen returning one.
Pose _restOf(Step step, Learned learned, double t) {
  final known = learned.rest;
  if (known != null) return known;
  var low = learned.seen.floorToDouble();
  final first = step(low, learned.start);
  if (first == null) {
    final empty = <String, double>{};
    learned.rest = empty;
    return empty;
  }
  var lowPose = first;
  var high = math.max(1.0, t.ceilToDouble());
  while (high - low > 1) {
    final middle = ((low + high) / 2).floorToDouble();
    final pose = step(middle, learned.start);
    if (pose == null) {
      high = middle;
    } else {
      low = middle;
      lowPose = pose;
    }
  }
  learned.rest = lowPose;
  return lowPose;
}

Pose _pick(Pose pose, Set<String> names) {
  final Pose out = {};
  for (final name in names) {
    final value = pose[name];
    if (value != null) out[name] = value;
  }
  return out;
}

/// The segment's start, learned once: its lane's own pose and speed at its start per property;
/// one nothing in the lane has written comes from below, or is the identity.
Learned learn<N>(ElementState<N> element, RunState<N> run, int i) {
  if (i < 0 || i >= run.segments.length) {
    throw RangeError('gerak: run ${run.id} has no segment $i');
  }
  final segment = run.segments[i];
  switch (segment) {
    case StopSegment():
      throw RangeError('gerak: segment $i of run ${run.id} is a stop');
    case MoveSegment():
      return segment.learned ?? _learnMove(element, run, i, segment);
  }
}

Learned _learnMove<N>(
  ElementState<N> element,
  RunState<N> run,
  int i,
  MoveSegment segment,
) {
  final lane = run.lane;
  final at = segment.from;
  final epoch = envelopeAt(lane.events, at, lane.epoch).epoch;
  Pose viewAt(double time) {
    final own = lanePose(element, lane, time, LaneCut(run, i), epoch);
    final below = compose(element, time, lane);
    final names = {...element.rest.keys, ...below.keys, ...own.keys};
    final Pose view = {};
    for (final name in names) {
      view[name] = own[name] ?? _fallback(lane.mode, below, name);
    }
    return view;
  }

  return withSample(null, () {
    final now = viewAt(at);
    final before = withSample(at, () => viewAt(at - 1));
    final Pose speed = {};
    for (final MapEntry(key: name, :value) in now.entries) {
      speed[name] = (value - (before[name] ?? value)) * 1000;
    }
    final mode = lane.mode;
    final calm = element.calm;
    final probe = segment.step(
      0,
      Start(at: at, pose: now, speed: speed, mode: mode, calm: calm),
    );
    final props = probe == null ? <String>{} : probe.keys.toSet();
    // A key the move returns that nothing has written starts at its identity, at rest.
    var addedIdentity = false;
    for (final name in props) {
      if (!now.containsKey(name)) {
        now[name] = identity(name);
        speed[name] = 0;
        addedIdentity = true;
      }
    }
    final Pose held = {};
    if (i > 0) {
      for (final MapEntry(key: name, :value)
          in (runPose(element, run, at, i) ?? const <String, double>{})
              .entries) {
        if (!props.contains(name)) held[name] = value;
      }
    }
    final begun = Start(
      at: at,
      pose: _pick(now, props),
      speed: _pick(speed, props),
      mode: mode,
      calm: calm,
    );
    final on = run.time;
    final isValueRun = on != null && on is! PausableTimeState;
    final valuePose = isValueRun
        ? segment.step(readValue(on, at), begun)
        : null;
    final done = isValueRun && valuePose == null;
    var calmCut = false;
    if (calm && props.isNotEmpty) {
      final initial = isValueRun
          ? valuePose
          : (addedIdentity ? segment.step(0, begun) : probe);
      if (initial != null) {
        for (final MapEntry(key: name, :value) in initial.entries) {
          final fromValue = begun.pose[name] ?? identity(name);
          if ((value - fromValue).abs() > 1e-9) {
            calmCut = true;
            break;
          }
        }
      }
    }
    final learned = Learned(
      start: begun,
      props: props,
      held: held,
      rest: null,
      endedAt: done ? at : null,
      seen: 0,
      calmCut: calmCut,
    );
    segment.learned = learned;
    assert(() {
      // A move that ended at once holds its last pose, which leaves nothing out.
      if (!segment.policyOnly || i == 0 || props.isEmpty) return true;
      final before = run.segments[i - 1];
      if (before is! MoveSegment) return true;
      final dropped = {...?before.learned?.props}..removeAll(props);
      if (dropped.isNotEmpty) {
        element.debugOnDroppedKeys?.call(run, dropped, calm: calm);
      }
      return true;
    }());
    return learned;
  });
}

double _fallback(LaneMode mode, Pose below, String name) {
  switch (mode) {
    case LaneMode.replace:
      return below[name] ?? identity(name);
    case LaneMode.add:
      return identity(name);
  }
}

/// Forgets what segments starting at or after [time] learned, since a call at [time] may change it.
void forget<N>(ElementState<N> element, double time) {
  for (final lane in lanesInOrder(element)) {
    for (final run in lane.runs) {
      run.lastEvalTime = null;
      for (final segment in run.segments) {
        if (segment.from < time) continue;
        switch (segment) {
          case MoveSegment():
            segment.learned = null;
          case StopSegment():
            segment.frozen = null;
        }
      }
    }
  }
}

/// Learns, now, every segment that starts at or before [now] and has not learned yet.
void learnStarted<N>(ElementState<N> element, double now) {
  for (final lane in lanesInOrder(element)) {
    for (final run in lane.runs) {
      for (var i = 0; i < run.segments.length; i += 1) {
        final segment = run.segments[i];
        if (segment.from > now) continue;
        switch (segment) {
          case MoveSegment():
            learn(element, run, i);
          case StopSegment():
            runPose(element, run, segment.from, i + 1);
        }
      }
    }
  }
}

/// Clears and returns whether any started segment of [element] snapped under reduced motion.
bool takeCalmCuts<N>(ElementState<N> element, double now) {
  var cut = false;
  for (final lane in lanesInOrder(element)) {
    for (final run in lane.runs) {
      for (final segment in run.segments) {
        if (segment.from > now) continue;
        if (segment is MoveSegment) {
          final learned = segment.learned;
          if (learned != null && learned.calmCut) {
            learned.calmCut = false;
            cut = true;
          }
        }
      }
    }
  }
  return cut;
}

/// Transitions [element]'s active runs at [now] to [calm], splitting running timed segments at
/// [now] and refreshing value-driven segments' [Start.calm] in place.
void updateElementPolicy<N>(
  ElementState<N> element,
  double now, {
  required bool calm,
  required void Function(double at, ElementState<N> element) onStart,
}) {
  element.calm = calm;
  for (final lane in lanesInOrder(element)) {
    for (final run in lane.runs) {
      if (run.dropped || run.startAt > now) continue;
      final i = _segmentAt(run, now, run.segments.length);
      if (i < 0) continue;
      final segment = run.segments[i];
      if (segment is! MoveSegment || segment.from == now) continue;
      if (runStatus(element, run, now) != RunStatus.running) continue;
      final on = run.time;
      if (on == null || on is PausableTimeState) {
        final next = MoveSegment(
          now,
          segment.step,
          timing: segment.timing,
          policyOnly: true,
        );
        if (on is PausableTimeState) next.base = readingAt(on, now);
        run.segments.add(next);
        run.lastEvalTime = null;
        onStart(now, element);
      } else {
        _refreshValueSegmentCalm(element, run, i, segment, on, now);
      }
    }
  }
}

void _refreshValueSegmentCalm<N>(
  ElementState<N> element,
  RunState<N> run,
  int i,
  MoveSegment segment,
  ValueState on,
  double now,
) {
  final old = learn(element, run, i);
  final currentVal = readValue(on, now);
  final before = segment.step(currentVal, old.start);
  final s = old.start;
  final nextStart = Start(
    at: s.at,
    pose: s.pose,
    speed: s.speed,
    mode: s.mode,
    calm: element.calm,
  );
  final after = segment.step(currentVal, nextStart);
  run.lastEvalTime = null;
  if (after == null) {
    segment.learned = Learned(
      start: nextStart,
      props: old.props,
      held: old.held,
      rest: before ?? _pick(s.pose, old.props),
      endedAt: now,
      seen: old.seen,
    );
    return;
  }
  var calmCut = false;
  for (final MapEntry(key: name, :value) in after.entries) {
    final prev = before?[name] ?? s.pose[name] ?? identity(name);
    if ((value - prev).abs() > 1e-9) {
      calmCut = true;
      break;
    }
  }
  final nextProps = {...old.props, ...after.keys};
  final nextPose = Pose.of(s.pose);
  final nextSpeed = Pose.of(s.speed);
  for (final name in after.keys) {
    nextPose.putIfAbsent(name, () => identity(name));
    nextSpeed.putIfAbsent(name, () => 0);
  }
  segment.learned = Learned(
    start: nextProps.length == old.props.length
        ? nextStart
        : Start(
            at: s.at,
            pose: nextPose,
            speed: nextSpeed,
            mode: s.mode,
            calm: element.calm,
          ),
    props: nextProps,
    held: old.held,
    rest: null,
    endedAt: null,
    seen: old.seen,
    calmCut: calmCut,
  );
}

/// Whether every property the run has claimed by [time] has been claimed by a later run in its lane.
bool takenOver<N>(ElementState<N> element, RunState<N> run, double time) {
  if (run.dropped) return true;
  if (run.startAt > time || run.segments.any((s) => s.from > time)) {
    return false;
  }
  final lane = run.lane;
  final at = lane.runs.indexOf(run);
  if (at < 0) return true;
  final later = <String>{};
  for (final other in lane.runs.sublist(at + 1)) {
    if (other.startAt <= time) later.addAll(claims(element, other, time));
  }
  for (final name in claims(element, run, time)) {
    if (!later.contains(name)) return false;
  }
  return true;
}

bool _hasAnyClaim<N>(ElementState<N> element, RunState<N> run, double time) {
  if (run.claimed.isNotEmpty) return true;
  for (var i = 0; i < run.segments.length; i += 1) {
    final segment = run.segments[i];
    if (segment.from > time) continue;
    if (segment is MoveSegment && learn(element, run, i).props.isNotEmpty) {
      return true;
    }
  }
  return false;
}

/// Drops what no query at or after [time] can see: runs a release emptied out, runs a later run
/// has fully taken over, and segments a later segment replaced.
void prune<N>(ElementState<N> element, double time) {
  for (final lane in lanesInOrder(element)) {
    final double epoch;
    if (lane.events.isEmpty) {
      epoch = lane.epoch;
    } else {
      final envelope = envelopeAt(lane.events, time, lane.epoch);
      epoch = envelope.epoch;
      if (!envelope.fading && envelope.weight == 1) {
        lane.epoch = epoch;
        var hasExpired = false;
        for (final event in lane.events) {
          if (event.at <= time) {
            hasExpired = true;
            break;
          }
        }
        if (hasExpired) {
          lane.events = lane.events.where((event) => event.at > time).toList();
        }
      }
    }
    final runs = lane.runs;
    if (runs.isEmpty) continue;
    if (runs.length == 1) {
      final run = runs[0];
      final gone =
          run.startAt < epoch ||
          (run.startAt <= time &&
              _allBegun(run, time) &&
              !_hasAnyClaim(element, run, time));
      if (gone) {
        run.dropped = true;
        runs.clear();
      } else {
        _fold(element, run, time);
      }
      continue;
    }
    var anyDropped = false;
    for (final run in runs) {
      if (run.startAt < epoch || takenOver(element, run, time)) {
        run.dropped = true;
        anyDropped = true;
      }
    }
    if (anyDropped) {
      runs.removeWhere((run) => run.dropped);
    }
    for (final run in runs) {
      _fold(element, run, time);
    }
  }
}

/// Whether every segment of [run] has begun by [time].
bool _allBegun<N>(RunState<N> run, double time) {
  for (final segment in run.segments) {
    if (segment.from > time) return false;
  }
  return true;
}

void _fold<N>(ElementState<N> element, RunState<N> run, double time) {
  final last = run.segments.length - 1;
  if (last < 1) return;
  final latest = run.segments[last];
  if (latest.from > time) return;
  switch (latest) {
    case MoveSegment():
      learn(element, run, last);
    case StopSegment():
      runPose(element, run, latest.from, last + 1);
  }
  run.claimed.addAll(claims(element, run, time, last));
  run.segments = [latest];
}
