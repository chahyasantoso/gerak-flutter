import 'element.dart';
import 'envelope.dart';
import 'types.dart';
import 'value.dart';

/// A segment as it was, with what it had learned by then. [endedAt] and [rest] are that learning's
/// own, which a value ending the move changes in place.
typedef _SegmentMemo = ({
  Segment segment,
  Learned? learned,
  double? endedAt,
  Pose? rest,
  Pose? frozen,
});

final class _RunMemo<N> {
  final RunState<N> run;
  final List<_SegmentMemo> segments;
  final Set<String> claimed;

  _RunMemo(this.run)
    : claimed = {...run.claimed},
      segments = [
        for (final segment in run.segments)
          switch (segment) {
            MoveSegment(:final learned) => (
              segment: segment,
              learned: learned,
              endedAt: learned?.endedAt,
              rest: learned?.rest,
              frozen: null,
            ),
            StopSegment(:final frozen) => (
              segment: segment,
              learned: null,
              endedAt: null,
              rest: null,
              frozen: frozen,
            ),
          },
      ];

  void restore() {
    run
      ..dropped = false
      ..lastEvalTime = null
      ..segments = [for (final memo in segments) memo.segment];
    run.claimed
      ..clear()
      ..addAll(claimed);
    for (final memo in segments) {
      switch (memo.segment) {
        case final MoveSegment segment:
          segment.learned = memo.learned
            ?..endedAt = memo.endedAt
            ..rest = memo.rest;
        case final StopSegment segment:
          segment.frozen = memo.frozen;
      }
    }
  }
}

final class _LaneMemo<N> {
  final LaneState<N> lane;
  final LaneMode mode;
  final double order;
  final LaneWeight weight;
  final double epoch;
  final List<FadeEvent> events;
  final List<_RunMemo<N>> runs;

  _LaneMemo(this.lane)
    : mode = lane.mode,
      order = lane.order,
      weight = lane.weight,
      epoch = lane.epoch,
      events = [...lane.events],
      runs = [for (final run in lane.runs) _RunMemo(run)];

  void restore() {
    lane
      ..mode = mode
      ..order = order
      ..weight = weight
      ..epoch = epoch
      ..events = [...events];
    lane.runs.clear();
    for (final memo in runs) {
      memo.restore();
      lane.runs.add(memo.run);
    }
  }
}

/// All that says how an element moves, as it was until the clock read [until]: the lanes, runs and
/// segments are the element's own, put back in place by [restore].
final class ElementMemo<N> {
  final ElementState<N> element;
  final double until;
  final double? removeAt;
  final bool calm;
  final bool leaving;
  final List<_LaneMemo<N>> _lanes;
  final _LaneMemo<N> _exit;

  ElementMemo(this.element, this.until)
    : removeAt = element.removeAt,
      calm = element.calm,
      leaving = element.notifiedLeaving,
      _lanes = [for (final lane in element.lanes) _LaneMemo(lane)],
      _exit = _LaneMemo(element.exit);

  void restore() {
    element
      ..removeAt = removeAt
      ..calm = calm
      ..notifiedLeaving = leaving
      ..orderedLanes = null;
    element.lanes.clear();
    for (final memo in _lanes) {
      memo.restore();
      element.lanes.add(memo.lane);
    }
    _exit.restore();
  }

  /// The runs it holds, over all lanes.
  Iterable<RunState<N>> get runs => [
    for (final lane in [..._lanes, _exit])
      for (final memo in lane.runs) memo.run,
  ];
}

/// Every run [element] holds now, over all lanes.
Iterable<RunState<N>> runsOf<N>(ElementState<N> element) => [
  for (final lane in [...element.lanes, element.exit]) ...lane.runs,
];

/// An element that was let go at [at], with how it was tied to the others.
final class GoneElement<N> {
  final ElementState<N> element;
  final double at;
  final bool reader;
  final Set<ElementState<N>> dependents;
  final Set<ElementState<N>> inputs;
  const GoneElement({
    required this.element,
    required this.at,
    required this.reader,
    required this.dependents,
    required this.inputs,
  });
}

/// Something asked for at [made] that happened at [fired], such as a timer.
typedef Fired<T> = ({T what, double made, double fired});

/// What an engine keeps to show its last [ms] again and go on from any moment in them.
///
/// Between two calls an element is a pure function of the time, so what it was before each call
/// that changed it is all there is to keep; values keep their own past.
final class EngineHistory<N, T, C> {
  final double ms;

  /// The oldest time all it takes is still kept for.
  double from = double.negativeInfinity;
  final Map<ElementState<N>, List<ElementMemo<N>>> _memos = {};
  final Map<ElementState<N>, double> _born = {};
  final List<({double until, MotionPolicy policy})> _policies = [];
  final Set<ValueState> _values = {};

  /// The elements let go, oldest first.
  final List<GoneElement<N>> gone = [];

  /// The timers and cues that went off.
  final List<Fired<T>> timers = [];
  final List<Fired<C>> cues = [];

  EngineHistory(this.ms);

  void addElement(ElementState<N> element, double now) => _born[element] = now;

  void addValue(ValueState value) => _values.add(value);

  Iterable<ValueState> get values => _values;

  /// Keeps [element] as it is until [now], before a call then changes it. False when what it was
  /// before now is kept already.
  bool remember(ElementState<N> element, double now) {
    final memos = _memos[element] ??= [];
    if (memos.isNotEmpty && memos.last.until >= now) return false;
    for (final run in runsOf(element)) {
      final time = run.time;
      if (time is PausableTimeState) fixRunBases(run, time, now);
    }
    memos.add(ElementMemo(element, now));
    return true;
  }

  /// Takes back the last [remember] of [element], which nothing changed after.
  void forgetLast(ElementState<N> element) => _memos[element]?.removeLast();

  void rememberPolicy(MotionPolicy policy, double now) =>
      _policies.add((until: now, policy: policy));

  bool isBornBy(ElementState<N> element, double time) =>
      (_born[element] ?? double.negativeInfinity) <= time;

  /// What [element] was at [time], or null when nothing changed it since.
  ElementMemo<N>? memoAt(ElementState<N> element, double time) {
    for (final memo in _memos[element] ?? <ElementMemo<N>>[]) {
      if (memo.until > time) return memo;
    }
    return null;
  }

  /// The policy at [time], or null when it is still the one now.
  MotionPolicy? policyAt(double time) {
    for (final entry in _policies) {
      if (entry.until > time) return entry.policy;
    }
    return null;
  }

  /// The runs kept from after [time] for [element].
  Iterable<RunState<N>> runsAfter(ElementState<N> element, double time) => [
    for (final memo in _memos[element] ?? <ElementMemo<N>>[])
      if (memo.until > time) ...memo.runs,
  ];

  void forgetElement(ElementState<N> element) {
    _memos.remove(element);
    _born.remove(element);
  }

  /// Forgets what happened after [time].
  void forgetAfter(double time) {
    for (final memos in _memos.values) {
      memos.removeWhere((memo) => memo.until > time);
    }
    _policies.removeWhere((entry) => entry.until > time);
    gone.removeWhere((entry) => entry.at > time);
    timers.removeWhere((entry) => entry.fired > time);
    cues.removeWhere((entry) => entry.fired > time);
    for (final value in _values) {
      forgetValueAfter(value, time);
    }
  }

  /// Forgets what only times before [time] need, and gives the elements let go by then.
  List<ElementState<N>> forgetBefore(double time) {
    if (time > from) from = time;
    for (final memos in _memos.values) {
      if (memos.isEmpty || memos.first.until > time) continue;
      memos.removeWhere((memo) => memo.until <= time);
    }
    if (_policies.isNotEmpty) {
      _policies.removeWhere((entry) => entry.until <= time);
    }
    if (timers.isNotEmpty) timers.removeWhere((entry) => entry.fired <= time);
    if (cues.isNotEmpty) cues.removeWhere((entry) => entry.fired <= time);
    if (gone.isEmpty || gone.first.at > time) return const [];
    final past = [
      for (final entry in gone)
        if (entry.at <= time) entry.element,
    ];
    gone.removeWhere((entry) => entry.at <= time);
    past.forEach(forgetElement);
    return past;
  }
}
