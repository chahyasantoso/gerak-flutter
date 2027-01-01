import 'dart:developer' as developer;
import 'dart:math' as math;

import '../moves/math/decay.dart' show decayRateNormal, decayRestSpeed;
import '../moves/math/numbers.dart' show mix;
import '../moves/math/spring.dart';
import 'compose.dart' show identity;
import 'element.dart';
import 'envelope.dart';
import 'history.dart';
import 'starts.dart';
import 'types.dart';
import 'value.dart';

const _main = 'main';
const LaneWeight _full = FixedLaneWeight(1);

typedef _OnError = void Function(Object error, StackTrace stack);

/// What a watcher reads: a value, the clock's time, or an element's composed pose key.
sealed class _Watched<N> {
  const _Watched();
}

final class _WatchedValue<N> extends _Watched<N> {
  final ValueState state;
  const _WatchedValue(this.state);
}

final class _WatchedTime<N> extends _Watched<N> {
  const _WatchedTime();
}

final class _WatchedPose<N> extends _Watched<N> {
  final ElementState<N> element;
  final String key;
  const _WatchedPose(this.element, this.key);
}

final Move<Pose> _holdPose = Move<Pose>(
  (t, _, pose, _) => t <= 0 ? pose : null,
  name: 'set',
);

final class _AfterTimer {
  final double made;
  final double at;
  final void Function() fn;
  const _AfterTimer(this.made, this.at, this.fn);
}

final class _PendingCue<N> {
  final String name;
  final double made;

  /// When it fires, or null for when [run] lands.
  final double? fireAt;
  final Run<Object?>? run;
  final ElementState<N>? element;
  final RunState<N>? runState;
  const _PendingCue({
    required this.name,
    required this.made,
    required this.fireAt,
    this.run,
    this.element,
    this.runState,
  });

  /// Whether it fires by [now]. A cue at a run's landing reads it afresh, since a change moves it;
  /// a run that has not started has no landing yet, and one that never says when it lands fires.
  bool isDue(double now) {
    if (fireAt case final at?) return at <= now;
    if ((runState?.startAt ?? now) > now) return false;
    return (run?.lands ?? now) <= now;
  }
}

final class _Watcher<N> {
  final List<_Watched<N>> sources;
  final void Function(List<double> values) fn;
  final bool stopOnError;

  /// The number of each source as it last passed them, once it has.
  List<double>? passed;

  _Watcher(this.sources, this.fn, this.stopOnError);
}

final class _Crossing {
  final double at;
  final int order;
  final void Function(Direction direction) listener;
  const _Crossing(this.at, this.order, this.listener);
}

final class _CrossGroup {
  final Set<_Crossing> entries;
  final void Function() stop;
  const _CrossGroup(this.entries, this.stop);
}

final class _SetCrossTracker {
  final Set<_Crossing> entries = {};
  double last;
  _SetCrossTracker(this.last);
}

/// An error caught to be thrown again once the work that met it is done.
final class _Caught {
  final Object error;
  final StackTrace stack;
  const _Caught(this.error, this.stack);

  Never rethrowIt() => Error.throwWithStackTrace(error, stack);
}

void _fireCrossings(
  Set<_Crossing> entries,
  double prev,
  double next,
  _OnError onError,
) {
  if (entries.isEmpty || next == prev || prev.isNaN || next.isNaN) return;
  final direction = next > prev ? Direction.forward : Direction.back;
  final passed = <_Crossing>[];
  for (final entry in entries) {
    final crossed = switch (direction) {
      Direction.forward => prev < entry.at && next >= entry.at,
      Direction.back => prev >= entry.at && next < entry.at,
    };
    if (crossed) passed.add(entry);
  }
  if (passed.isEmpty) return;
  passed.sort((a, b) {
    final byAt = switch (direction) {
      Direction.forward => a.at.compareTo(b.at),
      Direction.back => b.at.compareTo(a.at),
    };
    return byAt != 0 ? byAt : a.order.compareTo(b.order);
  });
  for (final entry in passed) {
    if (!entries.contains(entry)) continue;
    try {
      entry.listener(direction);
    } catch (error, stack) {
      entries.remove(entry);
      onError(error, stack);
    }
  }
}

/// The ids of a derived element's inputs when [params] are a derived run's params, else null. For
/// tools that read the engine's calls, such as the motion check.
List<int>? derivedInputs(Object? params) => params is _DerivedParams
    ? [for (final input in params.inputs) input.id]
    : null;

final class _DerivedParams<N> {
  final List<Element<N>> inputs;
  final Pose Function(List<Pose> poses) fn;
  const _DerivedParams(this.inputs, this.fn);
}

/// How many times a draw part way through a frame draws again for changes made during it, as by a
/// watcher; what is left after that waits for the next tick.
const _redrawLimit = 4;

bool _samePose(Pose a, Pose? b) {
  if (b == null || a.length != b.length) return false;
  // Every element is compared every frame: forEach reads the entries without building one each.
  var same = true;
  a.forEach((name, value) {
    if (same && b[name] != value) same = false;
  });
  return same;
}

void _drop<N>(RunState<N> run) {
  run.dropped = true;
  final lane = run.lane;
  lane.runs.remove(run);
  lane.events = lane.events.where((event) => !_startedBy(event, run)).toList();
}

bool _startedBy<N>(FadeEvent event, RunState<N> run) {
  switch (event) {
    case ReleaseEvent():
      return false;
    case StartEvent(:final seq):
      return seq == run.seq;
  }
}

/// Makes an engine that writes every element's pose through [writer] on [clock]'s frames,
/// starting under [policy].
///
/// With a [history] in ms, it keeps what it takes to show its last [history] ms again and to go on
/// from any moment in them: see [Engine.rewindTo]. A node taken out then stays hidden that long
/// before the writer is told to let it go, as a rewind may bring it back.
Engine<N> createEngine<N>({
  required Clock clock,
  required Writer<N> writer,
  MotionPolicy policy = MotionPolicy.full,
  double history = 0,
}) {
  if (history.isNaN || history < 0) {
    throw RangeError.value(
      history,
      'history',
      'gerak: history is a number of ms, at least 0',
    );
  }
  return _Engine<N>(clock, writer, policy, history);
}

/// The engine's own time: the clock's, less what rewinds have taken back.
final class _EngineClock implements Clock {
  final Clock base;
  double _takenBack = 0;

  /// The time it stands at while the engine is held in a rewind.
  double? held;

  /// The time it stands at while a timer that was due then runs.
  double? _due;

  _EngineClock(this.base);

  @override
  double now() => held ?? _due ?? base.now() - _takenBack;

  /// Now on the caller's clock, which a rewind doesn't take back.
  double get called => switch (_due) {
    final due? => due + _takenBack,
    null => base.now(),
  };

  /// Runs [fn] with the time standing at [due].
  void runAt(double due, void Function() fn) {
    final before = _due;
    _due = due;
    try {
      fn();
    } finally {
      _due = before;
    }
  }

  @override
  void schedule(void Function() tick) => base.schedule(tick);

  /// Goes on from where it is held.
  void release() {
    final from = held;
    if (from == null) return;
    _takenBack = base.now() - from;
    held = null;
    _due = null;
  }
}

final class _TimeSignal implements Signal {
  final Clock _clock;
  const _TimeSignal(this._clock);

  @override
  double get current => _clock.now();

  @override
  double get speed => 1000;
}

final class _EngineWorld<N> implements World {
  final _Engine<N> _engine;
  const _EngineWorld(this._engine);

  @override
  Pose poseOf(Identified element, double time) {
    final engine = _engine;
    final state = engine._byId[element.id];
    if (state == null) {
      throw RangeError(
        "gerak: element ${element.id} is not in this engine's page",
      );
    }
    if (time < engine._horizon) {
      throw RangeError(
        'gerak: $time is older than the engine keeps (${engine._horizon})',
      );
    }
    if (engine._reading.contains(element.id)) {
      throw RangeError(
        'gerak: element ${element.id} follows itself through a loop',
      );
    }
    engine._reading.add(element.id);
    try {
      return compose(state, time);
    } finally {
      engine._reading.remove(element.id);
    }
  }
}

/// An engine held at a moment of its past by [Engine.rewindTo].
final class _Hold<N> {
  /// The engine's time when the rewind began, and the oldest it can show.
  final double from;
  final double oldest;
  final MotionPolicy policy;
  final Map<ElementState<N>, GoneElement<N>> gone;

  /// What every element was when the rewind began.
  final Map<ElementState<N>, ElementMemo<N>> last;

  /// The elements whose nodes show now.
  Set<ElementState<N>> shown;

  _Hold({
    required this.from,
    required this.oldest,
    required this.policy,
    required this.gone,
    required this.last,
    required this.shown,
  });
}

/// The world a move of one element sees: reading another element marks it as a reader.
final class _OwnWorld<N> implements World {
  final _Engine<N> _engine;
  final ElementState<N> _state;
  const _OwnWorld(this._engine, this._state);

  @override
  Pose poseOf(Identified element, double time) {
    _engine._readers.add(_state);
    final clockTime = clockTimeOf(time);
    return outsideMove(() => _engine._world.poseOf(element, clockTime));
  }
}

final class _Engine<N> implements Engine<N> {
  final _EngineClock _clock;
  final Writer<N> _writer;
  MotionPolicy _policy;
  final Set<ElementState<N>> _elements = {};
  final Expando<bool> _ownHandles = Expando();
  final Set<ElementState<N>> _pendingCuts = {};

  /// Elements one of whose moves has read another element through `world.poseOf`.
  final Set<ElementState<N>> _readers = {};

  /// Elements with a segment that may not have learned yet, by the time it starts.
  final Starts<ElementState<N>> _starts = Starts();

  /// For each value, the elements that run on it or weight a lane by it, and the other way round.
  final Expando<Set<ElementState<N>>> _users = Expando();
  final Map<ElementState<N>, Set<ValueState>> _uses = {};
  final Map<int, ElementState<N>> _byId = {};

  /// For each element, the elements derived from it.
  final Map<ElementState<N>, Set<ElementState<N>>> _derivedFrom = {};
  final Set<int> _reading = {};
  double _horizon = double.negativeInfinity;
  late final World _world = _EngineWorld<N>(this);
  final Set<void Function(Call<N> call)> _listeners = {};
  final Expando<ValueState> _values = Expando();
  int _ids = 0;
  int _seq = 0;
  bool _scheduled = false;
  // How many draws are running, so a change a draw makes is not drawn inside it.
  int _drawing = 0;
  // Whether a change was made during a draw part way through a frame, so that draw draws again
  // before it returns.
  bool _redraw = false;
  bool _dirty = false;
  RunState<N>? _failed;

  final Set<_Watcher<N>> _watchers = {};

  /// The timers still to come, by the time they are due.
  final List<_AfterTimer> _afterTimers = [];
  final List<_PendingCue<N>> _pendingCues = [];
  final Set<void Function(CueEvent event)> _cueListeners = {};
  final Expando<({ElementState<N> element, RunState<N>? runState, int runId})>
  _runHandles = Expando();
  int _writesLastTick = 0;
  int _tickCount = 0;
  double _lastTickAt = 0;
  bool _debugFrozen = false;
  bool _frozenTickPending = false;
  ElementState<N>? _creating;
  final Expando<_SetCrossTracker> _setCrossings = Expando();
  final Expando<_CrossGroup> _watchedCrossings = Expando();
  final Expando<({ElementState<N> element, String key})> _elementSignals =
      Expando();
  final Set<SetValueState> _flingingValues = {};
  late final double _madeAt;
  int _crossOrder = 0;
  late final Signal _timeSignal = _TimeSignal(_clock);
  late final Move<_DerivedParams<N>> _derived = Move(
    (t, start, params, world) => params.fn(
      params.inputs.map((input) => world.poseOf(input, start.at + t)).toList(),
    ),
    name: 'derived',
  );

  /// What a rewind needs, or null when the engine was made with none.
  final EngineHistory<N, _AfterTimer, _PendingCue<N>>? _history;
  _Hold<N>? _hold;

  _Engine(Clock clock, this._writer, this._policy, double history)
    : _clock = _EngineClock(clock),
      _history = history > 0 ? EngineHistory(history) : null {
    _madeAt = _clock.now();
    EngineObserver.debugObserver?.onEngineCreated(this);
  }

  @override
  bool get debugFrozen => _debugFrozen;

  @override
  set debugFrozen(bool value) {
    if (_debugFrozen == value) return;
    _debugFrozen = value;
    if (!value && !disposed) {
      final hasWork =
          _frozenTickPending ||
          _elements.any((e) => e.awake) ||
          _afterTimers.isNotEmpty ||
          _pendingCues.isNotEmpty ||
          _flingingValues.isNotEmpty ||
          _watchers.isNotEmpty;
      _frozenTickPending = false;
      if (hasWork) _schedule();
    }
  }

  @override
  MotionPolicy get policy => _policy;

  @override
  set policy(MotionPolicy value) {
    _failed = null;
    _emit(PolicyCall(_calledAt, value));
    if (value == _policy) return;
    if (disposed) {
      _policy = value;
      return;
    }
    resume();
    final now = _clock.now();
    _Caught? caught;
    void onError(Object error, StackTrace stack) {
      caught ??= _Caught(error, stack);
    }

    _recover(now, _settleBefore, onError);
    _history?.rememberPolicy(_policy, now);
    _policy = value;
    final calm = value.isReduced;
    for (final element in _elements) {
      _wake(element);
      _remember(element, now);
      _recover(
        now,
        () => updateElementPolicy(
          element,
          now,
          calm: calm,
          onStart: _starts.push,
        ),
        onError,
      );
    }
    _recover(now, () => _relearn(now), onError);
    _schedule();
    caught?.rethrowIt();
  }

  /// What has been told of dropped keys: to the observer for each element, and printed for each move.
  final Set<(int?, String, String)> _debugTold = {};

  void _debugDropped(
    ElementState<N> element,
    RunState<N> run,
    Set<String> keys, {
    required bool calm,
  }) {
    final names = keys.join(', ');
    if (!_debugTold.add((element.id, run.move, names))) return;
    final dropped = DroppedKeys(
      node: element.node,
      move: run.move,
      keys: Set.unmodifiable(keys),
      calm: calm,
    );
    EngineObserver.debugObserver?.onDroppedKeys(this, dropped);
    if (_debugTold.add((null, run.move, names))) {
      // ignore: avoid_print
      print('gerak: $dropped');
    }
  }

  /// The leaving elements it has been told of that a run on them does nothing.
  final Set<int> _debugToldLeaving = {};

  void _debugRunOnLeaving(ElementState<N> element, String move) {
    if (!_elements.contains(element) || !_debugToldLeaving.add(element.id)) {
      return;
    }
    // ignore: avoid_print
    print(
      'gerak: the move "$move" on ${element.node} does nothing, because the element is leaving; '
      'call stay() first to call its exit off',
    );
  }

  Step _guard(RunState<N> run, Step step) => (t, start) {
    try {
      return step(t, start);
    } catch (_) {
      _failed ??= run;
      rethrow;
    }
  };

  /// The step a run on [time] takes: on a smoothed value, a move that returns null throws.
  Step _stepOn(ValueState? time, Step step) {
    switch (time) {
      case null:
      case SetValueState():
      case PausableTimeState():
        return step;
      case SmoothValueState():
        return (t, start) {
          final pose = step(t, start);
          if (pose == null) {
            throw RangeError(
              'gerak: a move on a smoothed value must not return null; wrap it with scrub',
            );
          }
          return pose;
        };
    }
  }

  /// The time on the caller's clock, which a rewind doesn't take back: what a [Call] is stamped with.
  double get _calledAt => _clock.called;

  /// The last time something was asked of the engine or drawn. What a late timer starts never begins
  /// before it, so that it changes nothing that was seen and comes after what was asked for before.
  double _touchedAt = double.negativeInfinity;

  void _emit(Call<N> call) {
    _touchedAt = _clock.now();
    for (final listener in [..._listeners]) {
      listener(call);
    }
  }

  /// With [drawNow] false, a change made part way through a frame still waits for the next tick.
  void _schedule({bool drawNow = true}) {
    if (disposed || _hold != null) return;
    // Part way through a frame, as while widgets build, this frame's tick has passed: write the
    // change now, or it shows a frame late. A draw that fails is left to the next tick to report.
    final clock = _clock.base;
    final midFrame = drawNow && clock is FrameAwareClock && clock.midFrame;
    if (midFrame && _drawing == 0) {
      // A clock that can hold the draw to later in the frame gets every change made before then
      // drawn once, together; any draw before then, as the engine's own tick, draws them too.
      if (clock is HoldingFrameClock && clock.holdDraw(_drawHeldChanges)) {
        _drawHeld = true;
        return;
      }
      try {
        draw();
        return;
      } on Object {
        // The tick below draws again and reports it.
      }
    }
    // Made during a draw, as by a watcher the tick calls: that draw draws again before it
    // returns, so this frame shows the change and no later draw in the frame (one a widget starts
    // while it builds) writes nodes that widget does not show. The tick is still asked for, for
    // what the draw leaves.
    if (midFrame && _drawing > 0) _redraw = true;
    if (_scheduled) return;
    _scheduled = true;
    _clock.schedule(_tick);
  }

  ValueState _stateOf(Signal value) {
    if (identical(value, _timeSignal)) {
      throw ArgumentError(
        "gerak: engine.time() cannot be a run's time, a lane's weight or a smooth source",
      );
    }
    if (_elementSignals[value] != null) {
      throw ArgumentError(
        "gerak: element.signal() cannot be a run's time, a lane's weight or a smooth source",
      );
    }
    final state = _values[value];
    if (state == null) {
      throw ArgumentError('gerak: this value was not made by this engine');
    }
    return state;
  }

  ValueState _weightState(Signal value) {
    final state = _stateOf(value);
    if (state is PausableTimeState) {
      throw ArgumentError("gerak: a pausable time cannot be a lane's weight");
    }
    return state;
  }

  Weight? _weightCall(LaneWeight? weight) {
    switch (weight) {
      case null:
        return null;
      case FixedLaneWeight(:final n):
        return FixedWeight(n);
      case ValueLaneWeight(:final value):
        return ValueWeight(value.id);
    }
  }

  bool _weightSettling(LaneWeight weight, double now) {
    switch (weight) {
      case FixedLaneWeight():
        return false;
      case ValueLaneWeight(:final value):
        return settling(value, now);
    }
  }

  bool _removedBy(ElementState<N> element, double now) {
    final at = element.removeAt;
    return at != null && now >= at;
  }

  bool _active(ElementState<N> element, double now) {
    if (element.written == null || element.removeAt != null) return true;
    for (final lane in lanesInOrder(element)) {
      if (_weightSettling(lane.weight, now)) return true;
      final events = lane.events;
      if (events.isNotEmpty) {
        if (envelopeAt(events, now, lane.epoch).fading) return true;
        for (final event in events) {
          if (event.at > now) return true;
        }
      }
      for (final run in lane.runs) {
        if (run.startAt > now || moving(element, run, now)) return true;
      }
    }
    return false;
  }

  /// Adds [timer] after those that are due before it or with it.
  void _addTimer(_AfterTimer timer) {
    var i = _afterTimers.length;
    while (i > 0 && _afterTimers[i - 1].at > timer.at) {
      i -= 1;
    }
    _afterTimers.insert(i, timer);
  }

  /// Calls each due one-shot timer, taken out first, with the time standing at when it was due.
  void _runTimers(_OnError onError) {
    if (_afterTimers.isEmpty) return;
    for (final timer in [..._afterTimers]) {
      if (disposed || _hold != null) break;
      final now = _clock.now();
      if (timer.at > now) break;
      if (!_afterTimers.remove(timer)) continue;
      final due = math.min(now, math.max(timer.at, _touchedAt));
      _history?.timers.add((what: timer, made: timer.made, fired: due));
      try {
        _clock.runAt(due, timer.fn);
      } catch (error, stack) {
        onError(error, stack);
      }
    }
  }

  bool _isRunCueCancelled(_PendingCue<N> cue, double now) {
    final runState = cue.runState;
    final element = cue.element;
    if (runState == null || element == null) return false;
    if (runState.dropped) return true;
    if (!_elements.contains(element)) return true;
    if (isRunStopped(runState, now)) return true;
    final myProps = claims(element, runState, now);
    for (final other in runState.lane.runs) {
      if (other.dropped ||
          other.seq <= runState.seq ||
          other.startAt > now ||
          other.startAt < runState.startAt) {
        continue;
      }
      if (myProps.isEmpty) return true;
      final otherProps = claims(element, other, now);
      for (final prop in otherProps) {
        if (myProps.contains(prop)) return true;
      }
    }
    return false;
  }

  /// Evaluates due cues, skipping cancelled run-bound cues and pruning cancelled pending cues.
  void _runCues(double now, _OnError onWatchError) {
    if (_pendingCues.isEmpty) return;
    for (final cue in [..._pendingCues]) {
      if (disposed || _hold != null) break;
      if (!_pendingCues.contains(cue)) continue;
      if (_isRunCueCancelled(cue, now)) {
        _pendingCues.remove(cue);
        continue;
      }
      if (!cue.isDue(now)) continue;
      _pendingCues.remove(cue);
      _history?.cues.add((what: cue, made: cue.made, fired: now));
      final runState = cue.runState;
      final CueEvent event = runState == null
          ? TimedCue(at: now, name: cue.name)
          : RunCue(
              at: now,
              name: cue.name,
              runId: runState.id,
              move: runState.move,
            );
      for (final listener in [..._cueListeners]) {
        if (!_cueListeners.contains(listener)) continue;
        try {
          listener(event);
        } catch (error, stack) {
          _cueListeners.remove(listener);
          onWatchError(error, stack);
        }
      }
      EngineObserver.debugObserver?.onCue(this, event);
    }
    if (!disposed && _pendingCues.isNotEmpty) {
      _pendingCues.removeWhere((cue) => _isRunCueCancelled(cue, now));
    }
  }

  /// Cuts the element and every element derived from it, transitively, at the next frame.
  void _markCut(ElementState<N> element) {
    final cutting = [element];
    final seen = <ElementState<N>>{};
    while (cutting.isNotEmpty) {
      final cut = cutting.removeLast();
      if (!seen.add(cut)) continue;
      cut.awake = true;
      _pendingCuts.add(cut);
      cutting.addAll(_derivedFrom[cut] ?? const {});
    }
    for (final reader in _readers) {
      reader.awake = true;
    }
  }

  void _wake(ElementState<N> element) {
    final pending = [element];
    final seen = <ElementState<N>>{};
    while (pending.isNotEmpty) {
      final next = pending.removeLast();
      if (!seen.add(next)) continue;
      next.awake = true;
      final dependents = _derivedFrom[next];
      if (dependents != null) pending.addAll(dependents);
    }
    for (final reader in _readers) {
      reader.awake = true;
    }
  }

  bool _canSleep(ElementState<N> element, double now) {
    for (final lane in lanesInOrder(element)) {
      if (lane.events.isNotEmpty) return false;
      for (final run in lane.runs) {
        if (run.startAt > now || run.segments.length > 1) return false;
      }
    }
    return true;
  }

  void _detach(ElementState<N> element) {
    final history = _history;
    if (history != null) {
      history.gone.add(
        GoneElement(
          element: element,
          at: _clock.now(),
          reader: _readers.contains(element),
          dependents: {...?_derivedFrom[element]},
          inputs: {
            for (final MapEntry(:key, :value) in _derivedFrom.entries)
              if (value.contains(element)) key,
          },
        ),
      );
    }
    _unlink(element);
    // A rewind may bring it back, so its node only hides until it no longer can.
    if (!disposed) _writer.detach(element.node, keep: history != null);
    _dirty = true;
  }

  /// Takes [element] out of all that finds it.
  void _unlink(ElementState<N> element) {
    _elements.remove(element);
    _starts.forget(element);
    _readers.remove(element);
    for (final used in _uses[element] ?? const <ValueState>{}) {
      _users[used]?.remove(element);
    }
    _uses.remove(element);
    _derivedFrom.remove(element);
    for (final dependents in _derivedFrom.values) {
      dependents.remove(element);
    }
    _byId.remove(element.id);
  }

  /// Keeps what [element] is for a rewind, before a call at [now] changes it.
  void _remember(ElementState<N> element, double now) =>
      _history?.remember(element, now);

  /// Prunes [element], keeping what it was for a rewind when that drops anything.
  void _prune(ElementState<N> element, double now) {
    final history = _history;
    if (history == null || !mayPrune(element)) {
      prune(element, now - 1);
      return;
    }
    final before = heldBy(element);
    final kept = history.remember(element, now);
    prune(element, now - 1);
    if (kept && heldBy(element) == before) history.forgetLast(element);
  }

  /// Lets go of the nodes that no rewind can bring back any more.
  void _forgetBefore(double time) {
    final history = _history;
    if (history == null) return;
    final past = history.forgetBefore(time);
    if (past.isEmpty) return;
    final inUse = _nodesInUse(history);
    for (final element in past) {
      if (disposed) return;
      if (inUse.contains(element.node)) continue;
      _writer.detach(element.node);
      _dirty = true;
    }
  }

  /// The nodes with an element, or with one that a rewind can bring back: one made again on the
  /// node of an element let go keeps it.
  Set<N> _nodesInUse(EngineHistory<N, _AfterTimer, _PendingCue<N>> history) => {
    for (final element in _elements) element.node,
    for (final gone in history.gone) gone.element.node,
  };

  void _use(ElementState<N> element, ValueState value) {
    (_users[value] ??= {}).add(element);
    (_uses[element] ??= {}).add(value);
  }

  /// Fixes what every started segment learned, before a call at now changes them.
  double _settleBefore() {
    final now = _clock.now();
    for (
      var next = _starts.first();
      next != null && next.at <= now;
      next = _starts.first()
    ) {
      if (_elements.contains(next.item)) {
        learnStarted(next.item, now);
        if (takeCuts(next.item, now)) _markCut(next.item);
      }
      _starts.shift();
    }
    return now;
  }

  /// After a call at now: the elements it can have changed forget and relearn what started at or
  /// after it. Every other element neither changed nor reads one that did.
  void _relearn(double now, [Set<ElementState<N>>? changed]) {
    final which = changed ?? _elements;
    for (final element in which) {
      forget(element, now);
    }
    for (final element in which) {
      learnStarted(element, now);
    }
    for (final element in which) {
      if (takeCuts(element, now)) _markCut(element);
    }
  }

  /// The element a call changed, and every element that may read it.
  Set<ElementState<N>> _around(ElementState<N> element) => {
    element,
    ..._readers,
  };

  /// The run the last throw was blamed on, clearing the mark.
  RunState<N>? _takeFailed() {
    final run = _failed;
    _failed = null;
    return run;
  }

  /// Runs [work]; when a move throws, drops its run, relearns every element and runs [work] again.
  T _recover<T>(double now, T Function() work, _OnError onError) {
    while (true) {
      _failed = null;
      try {
        return work();
      } catch (error, stack) {
        _dropFailed(error, stack, now, onError);
      }
    }
  }

  /// After [error] from a move: reports it, drops the run it is blamed on and relearns every
  /// element. Throws it again when no run that can still run is blamed. The draw calls this from
  /// its own catch, so the work it does for each element every frame makes no closure.
  void _dropFailed(
    Object error,
    StackTrace stack,
    double now,
    _OnError onError,
  ) {
    var bad = _takeFailed();
    // A dropped run never runs again, so its mark here would only repeat the same throw.
    if (bad == null || bad.dropped) Error.throwWithStackTrace(error, stack);
    onError(error, stack);
    for (final el in _elements) {
      el.awake = true;
    }
    while (bad != null) {
      _drop(bad);
      try {
        _relearn(now);
        break;
      } catch (_) {
        bad = _takeFailed();
        if (bad == null || bad.dropped) rethrow;
      }
    }
  }

  double _watchedAt(_Watched<N> source, double now) {
    switch (source) {
      case _WatchedValue<N>(:final state):
        return valueAt(state, now);
      case _WatchedTime<N>():
        return now;
      case _WatchedPose<N>(:final element, :final key):
        if (_elements.contains(element)) {
          return compose(element, now)[key] ?? identity(key);
        }
        return element.written?[key] ?? identity(key);
    }
  }

  bool _watchedMoving(_Watched<N> source, double now) {
    switch (source) {
      case _WatchedValue<N>(:final state):
        return settling(state, now);
      case _WatchedTime<N>():
        return true;
      case _WatchedPose<N>(:final element):
        return _elements.contains(element) && _active(element, now);
    }
  }

  /// Calls each watcher of which a value changed since it last passed them; a throwing watcher is
  /// stopped.
  bool _runWatchers(double now, _OnError onError) {
    bool same(double a, double b) => a == b || (a.isNaN && b.isNaN);
    var fired = false;
    for (final watcher in [..._watchers]) {
      if (!_watchers.contains(watcher)) continue;
      final values = [
        for (final source in watcher.sources) _watchedAt(source, now),
      ];
      final last = watcher.passed;
      if (last != null &&
          values.indexed.every((entry) => same(entry.$2, last[entry.$1]))) {
        continue;
      }
      watcher.passed = values;
      fired = true;
      try {
        watcher.fn(values);
      } catch (error, stack) {
        if (watcher.stopOnError) _watchers.remove(watcher);
        onError(error, stack);
      }
    }
    return fired;
  }

  void Function() _addWatcher(
    List<_Watched<N>> sources,
    void Function(List<double> values) fn, {
    bool stopOnError = true,
  }) {
    final watcher = _Watcher<N>(sources, fn, stopOnError);
    _watchers.add(watcher);
    _schedule();
    return () {
      _watchers.remove(watcher);
    };
  }

  ValueState _watchedState(Signal signal) {
    final state = _values[signal];
    if (state == null) {
      throw ArgumentError('gerak: this value was not made by this engine');
    }
    return state;
  }

  _Watched<N> _watched(Signal signal) {
    if (identical(signal, _timeSignal)) return _WatchedTime<N>();
    return switch (_elementSignals[signal]) {
      (:final element, :final key) => _WatchedPose<N>(element, key),
      null => _WatchedValue<N>(_watchedState(signal)),
    };
  }

  @override
  void Function() watch(Signal signal, void Function(double value) fn) =>
      _addWatcher([_watched(signal)], (values) => fn(values.single));

  @override
  void Function() watchAny(
    Iterable<Signal> signals,
    void Function(List<double> values) fn,
  ) => _addWatcher([for (final signal in signals) _watched(signal)], fn);

  void Function() _crossWatched(
    Signal signal,
    _Watched<N> source,
    double initial,
    _Crossing entry,
  ) {
    var group = _watchedCrossings[signal];
    if (group == null) {
      final entries = <_Crossing>{};
      var prev = initial;
      late final _CrossGroup made;
      late final void Function() stop;
      stop = _addWatcher([source], (values) {
        final n = values.single;
        final before = prev;
        prev = n;
        _Caught? caught;
        _fireCrossings(entries, before, n, (error, stack) {
          caught ??= _Caught(error, stack);
        });
        if (entries.isEmpty && identical(_watchedCrossings[signal], made)) {
          _watchedCrossings[signal] = null;
          stop();
        }
        caught?.rethrowIt();
      }, stopOnError: false);
      made = _CrossGroup(entries, stop);
      group = made;
      _watchedCrossings[signal] = made;
    }
    group.entries.add(entry);
    final activeGroup = group;
    return () {
      activeGroup.entries.remove(entry);
      if (activeGroup.entries.isEmpty &&
          identical(_watchedCrossings[signal], activeGroup)) {
        _watchedCrossings[signal] = null;
        activeGroup.stop();
      }
    };
  }

  @override
  void Function() cross(
    Signal signal,
    double at,
    void Function(Direction direction) listener,
  ) {
    final entry = _Crossing(at, _crossOrder++, listener);
    final now = _clock.now();
    final source = _watched(signal);
    if (source case _WatchedValue(:final SetValueState state)) {
      final tracker =
          _setCrossings[state] ??
          (_setCrossings[state] = _SetCrossTracker(valueAt(state, now)));
      if (tracker.entries.isEmpty) tracker.last = valueAt(state, now);
      tracker.entries.add(entry);
      if (settling(state, now)) {
        _flingingValues.add(state);
        _schedule();
      }
      return () {
        tracker.entries.remove(entry);
      };
    }
    return _crossWatched(signal, source, _watchedAt(source, now), entry);
  }

  // Whether a change made part way through a frame waits for the draw its clock holds.
  bool _drawHeld = false;

  // The draw a [HoldingFrameClock] holds: nothing if a draw since has written the changes.
  void _drawHeldChanges() {
    if (!_drawHeld || disposed) return;
    try {
      draw();
    } on Object {
      // The tick draws again and reports it.
      _schedule(drawNow: false);
    }
  }

  @override
  void draw() {
    if (disposed || _hold != null) return;
    if (_debugFrozen) {
      _frozenTickPending = true;
      return;
    }
    _drawHeld = false;
    _drawing += 1;
    try {
      _draw();
      for (var pass = 0; _redraw && !disposed && pass < _redrawLimit; pass++) {
        _redraw = false;
        _draw();
      }
    } finally {
      _redraw = false;
      _drawing -= 1;
    }
  }

  void _draw() {
    if (_debugFrozen) {
      _frozenTickPending = true;
      return;
    }
    developer.Timeline.startSync('gerak.tick');
    _Caught? caught;
    try {
      _failed = null;
      var again = false;
      var writesThisTick = 0;
      // A drop can change elements already written this tick, so the next tick draws them again.
      void onError(Object error, StackTrace stack) {
        caught ??= _Caught(error, stack);
        again = true;
      }

      void onWatchError(Object error, StackTrace stack) {
        caught ??= _Caught(error, stack);
      }

      // First, so that this draw shows what they start.
      _runTimers(onWatchError);
      _redraw = false;
      if (disposed || _hold != null) {
        caught?.rethrowIt();
        return;
      }
      final now = _clock.now();
      _touchedAt = now;

      final leaving = <ElementState<N>>[];
      final candidates = <ElementState<N>>[];
      // The elements drawn and staying, pruned after: every awake one, unless a throw woke them all.
      final staying = <ElementState<N>>[];
      for (final element in [..._elements]) {
        if (!element.awake) continue;
        final isCreating = identical(element, _creating);
        if (!isCreating) element.drawn = true;
        if (_removedBy(element, now) && element.exit.runs.isEmpty) {
          leaving.add(element);
          continue;
        }
        if (_removedBy(element, now) && !element.notifiedLeaving) {
          element.notifiedLeaving = true;
          if (!disposed) _writer.leaving(element.node);
          if (disposed) return;
        }
        // Each step tries once in place and only on a throw goes through _recover, so a frame makes
        // no closure per element.
        Pose pose;
        _failed = null;
        try {
          pose = compose(element, now);
        } catch (error, stack) {
          _dropFailed(error, stack, now, onError);
          pose = _recover(now, () => compose(element, now), onError);
        }
        if (takeCuts(element, now)) _markCut(element);
        final cut = _pendingCuts.contains(element);
        if (element.written == null ||
            cut ||
            !_samePose(pose, element.written)) {
          if (cut) _writer.cut(element.node);
          developer.Timeline.startSync('gerak.write');
          try {
            _writer.write(element.node, pose);
          } finally {
            developer.Timeline.finishSync();
          }
          writesThisTick += 1;
          element.written = pose;
          _dirty = true;
        }
        if (_removedBy(element, now)) {
          bool exitMoving() {
            if (element.exit.runs.isEmpty) return false;
            return moving(element, element.exit.runs[0], now);
          }

          if (!_recover(now, exitMoving, onError)) {
            leaving.add(element);
            continue;
          }
        }
        bool active;
        _failed = null;
        try {
          active = _active(element, now);
        } catch (error, stack) {
          _dropFailed(error, stack, now, onError);
          active = _recover(now, () => _active(element, now), onError);
        }
        if (active) {
          again = true;
        } else if (!isCreating &&
            element.removeAt == null &&
            !_readers.contains(element)) {
          candidates.add(element);
        }
        staying.add(element);
      }
      for (final element in leaving) {
        _detach(element);
      }
      for (final element in caught != null ? [..._elements] : staying) {
        if (!element.awake || !_elements.contains(element)) continue;
        _failed = null;
        try {
          _prune(element, now);
        } catch (error, stack) {
          _dropFailed(error, stack, now, onError);
          _recover(now, () => _prune(element, now), onError);
        }
      }
      if (caught == null) {
        for (final element in candidates) {
          if (_elements.contains(element) && _canSleep(element, now)) {
            element.awake = false;
          }
        }
      }
      _horizon = now - 1;
      if (_history case final history?) {
        _forgetBefore(now - history.ms);
        if (history.gone.isNotEmpty) again = true;
      }
      if (_runWatchers(now, onWatchError)) _dirty = true;
      for (final state in [..._flingingValues]) {
        if (disposed) break;
        if (!_flingingValues.contains(state)) continue;
        final tracker = _setCrossings[state];
        if (tracker != null) {
          final next = valueAt(state, now);
          final before = tracker.last;
          tracker.last = next;
          _fireCrossings(tracker.entries, before, next, onWatchError);
        }
        if (settling(state, now)) {
          again = true;
        } else {
          _flingingValues.remove(state);
        }
      }
      for (final watcher in _watchers) {
        again =
            again ||
            watcher.sources.any((source) => _watchedMoving(source, now));
      }
      if (_afterTimers.isNotEmpty) again = true;
      _runCues(now, onWatchError);
      if (_pendingCues.isNotEmpty) again = true;
      if (_dirty) {
        _dirty = false;
        if (!disposed) _writer.flush();
      }
      _pendingCuts.clear();
      _writesLastTick = writesThisTick;
      _tickCount += 1;
      _lastTickAt = now;
      // What still moves is drawn at the next tick, not again in this draw.
      if (again) _schedule(drawNow: false);
      EngineObserver.debugObserver?.onTick(this, now, stats());
    } finally {
      developer.Timeline.finishSync();
    }
    caught?.rethrowIt();
  }

  void _tick() {
    _scheduled = false;
    if (_debugFrozen) {
      _frozenTickPending = true;
      return;
    }
    draw();
  }

  bool _disposed = false;

  @override
  bool get disposed {
    // A writer disposed first, as when its widget closes before the engine's owner stops it,
    // stops the engine too, so it never writes to it.
    if (!_disposed && _writer.disposed) _disposed = true;
    return _disposed;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _hold = null;
    _afterTimers.clear();
    _flingingValues.clear();
    _pendingCues.clear();
    _cueListeners.clear();
    _writer.dispose();
    EngineObserver.debugObserver?.onEngineDisposed(this);
  }

  @override
  bool get rewinding => _hold != null;

  @override
  double rewindTo(double time) {
    final history = _history;
    if (history == null) {
      throw StateError(
        'gerak: this engine keeps no history to rewind; give createEngine a history',
      );
    }
    if (time.isNaN) throw RangeError('gerak: rewindTo takes a time in ms');
    if (disposed) return _clock.now();
    final hold = _hold ??= _beginHold(history);
    final to = math.min(hold.from, math.max(hold.oldest, time));
    _emit(RewindCall(_calledAt, to));
    _show(history, hold, to);
    return to;
  }

  _Hold<N> _beginHold(EngineHistory<N, _AfterTimer, _PendingCue<N>> history) {
    _failed = null;
    final now = _clock.now();
    _recover(now, _settleBefore, (_, _) {});
    final all = {..._elements, for (final gone in history.gone) gone.element};
    for (final element in all) {
      for (final run in runsOf(element)) {
        final time = run.time;
        if (time is PausableTimeState) fixRunBases(run, time, now);
      }
    }
    return _Hold(
      from: now,
      oldest: [now - history.ms, history.from, _madeAt].reduce(math.max),
      policy: _policy,
      gone: {for (final gone in history.gone) gone.element: gone},
      last: {
        for (final element in all)
          element: ElementMemo(element, double.infinity),
      },
      shown: {..._elements},
    );
  }

  /// Puts everything back as it was at [to] and writes it.
  void _show(
    EngineHistory<N, _AfterTimer, _PendingCue<N>> history,
    _Hold<N> hold,
    double to,
  ) {
    _clock.held = to;
    _horizon = to - 1;
    _policy = history.policyAt(to) ?? hold.policy;
    final wasLeaving = {
      for (final element in hold.shown)
        if (element.notifiedLeaving) element,
    };
    _elements.clear();
    _byId.clear();
    // Every element first: one may read another.
    for (final MapEntry(key: element, value: last) in hold.last.entries) {
      final gone = hold.gone[element];
      if (!history.isBornBy(element, to) || (gone != null && gone.at <= to)) {
        continue;
      }
      (history.memoAt(element, to) ?? last).restore();
      unendAfter(element, to);
      _elements.add(element);
      _byId[element.id] = element;
    }
    for (final element in hold.shown.difference(_elements)) {
      _writer.detach(element.node, keep: true);
    }
    for (final element in _elements) {
      Pose pose;
      try {
        pose = compose(element, to);
      } on Object {
        // Its move throws, as it did then.
        pose = element.written ?? element.rest;
      }
      final leaving = element.notifiedLeaving;
      final shown = hold.shown.contains(element);
      final stays = shown && wasLeaving.contains(element) && !leaving;
      // Taken out and put back, a node that was leaving is in place again.
      if (stays) _writer.detach(element.node, keep: true);
      if (!shown || stays || !_samePose(pose, element.written)) {
        _writer.write(element.node, pose);
        element.written = pose;
      }
      if (leaving && !(shown && wasLeaving.contains(element))) {
        _writer.leaving(element.node);
      }
    }
    hold.shown = {..._elements};
    _writer.flush();
  }

  @override
  void resume() {
    final hold = _hold;
    final history = _history;
    if (hold == null || history == null) return;
    if (!disposed) _emit(ResumeCall(_calledAt));
    final to = _clock.now();
    _hold = null;
    _clock.release();
    if (disposed) return;

    // What was made after this moment never was.
    final unborn = <N>{};
    for (final MapEntry(key: element, value: last) in hold.last.entries) {
      final here = {...runsOf(element)};
      if (!_elements.contains(element)) {
        if (history.isBornBy(element, to)) {
          // Let go by then, but maybe shown on the way here: as it was when it went, for the next
          // rewind.
          last.restore();
          continue;
        }
        for (final run in [...last.runs, ...history.runsAfter(element, to)]) {
          run.dropped = true;
        }
        _unlink(element);
        history.forgetElement(element);
        unborn.add(element.node);
        continue;
      }
      for (final run in [...last.runs, ...history.runsAfter(element, to)]) {
        if (!here.contains(run)) run.dropped = true;
      }
    }
    for (final gone in hold.gone.values) {
      if (gone.at <= to || !_elements.contains(gone.element)) continue;
      if (gone.reader) _readers.add(gone.element);
      for (final dependent in gone.dependents) {
        if (_elements.contains(dependent)) {
          (_derivedFrom[gone.element] ??= {}).add(dependent);
        }
      }
      for (final input in gone.inputs) {
        if (_elements.contains(input)) {
          (_derivedFrom[input] ??= {}).add(gone.element);
        }
      }
    }

    // What went off after this moment is still to come, if it was asked for by then.
    for (final fired in history.timers) {
      if (fired.fired > to) _addTimer(fired.what);
    }
    _afterTimers.removeWhere((timer) => timer.made > to);
    for (final fired in history.cues) {
      if (fired.fired > to) _pendingCues.add(fired.what);
    }
    _pendingCues.removeWhere((cue) => cue.made > to);
    history.forgetAfter(to);

    for (final node in unborn.difference(_nodesInUse(history))) {
      _writer.detach(node);
      _dirty = true;
    }

    _pendingCuts.clear();
    for (final element in _elements) {
      element.awake = true;
      _starts.forget(element);
      for (final lane in lanesInOrder(element)) {
        if (lane.weight case ValueLaneWeight(:final value)) {
          _use(element, value);
        }
        for (final run in lane.runs) {
          if (run.time case final time?) _use(element, time);
          for (final segment in run.segments) {
            if (segment.from > to) _starts.push(segment.from, element);
          }
        }
      }
    }
    _Caught? caught;
    for (final value in history.values) {
      if (value is! SetValueState) continue;
      if (settling(value, to)) _flingingValues.add(value);
      final tracker = _setCrossings[value];
      if (tracker == null) continue;
      final before = tracker.last;
      tracker.last = valueAt(value, to);
      _fireCrossings(tracker.entries, before, tracker.last, (error, stack) {
        caught ??= _Caught(error, stack);
      });
    }
    _schedule(drawNow: false);
    caught?.rethrowIt();
  }

  void _checkLive() {
    if (disposed) throw StateError('gerak: element made on a disposed engine');
  }

  LaneState<N> _declare(
    ElementState<N> element,
    String name,
    LaneMode mode,
    double? order,
    LaneWeight? weight,
  ) {
    for (final existing in element.lanes) {
      if (existing.name != name) continue;
      existing.mode = mode;
      if (order != null && existing.order != order) {
        existing.order = order;
        element.orderedLanes = null;
      }
      existing.weight = weight ?? existing.weight;
      return existing;
    }
    final highest = element.lanes
        .map((candidate) => candidate.order)
        .fold(double.negativeInfinity, math.max<double>);
    final created = LaneState<N>(
      name,
      mode,
      order ?? highest + 1,
      element.lanes.length,
      weight ?? _full,
    );
    element.lanes.add(created);
    element.orderedLanes = null;
    return created;
  }

  LaneState<N>? _laneNamed(ElementState<N> element, String name) {
    for (final candidate in element.lanes) {
      if (candidate.name == name) return candidate;
    }
    return null;
  }

  RunState<N> _begin(
    ElementState<N> state,
    LaneState<N> lane,
    int runId,
    Step step,
    double startAt,
    ValueState? time,
    String moveName, {
    required bool Function(Start start) holds,
    bool cuts = false,
    MoveTiming? Function(Start start)? timing,
  }) {
    final run = RunState<N>(
      id: runId,
      seq: _seq++,
      lane: lane,
      move: moveName == '' ? 'anonymous' : moveName,
      startAt: startAt,
      time: time,
    );
    run.segments.add(
      MoveSegment(
        startAt,
        _guard(run, _stepOn(time, step)),
        holds: holds,
        cuts: cuts,
        timing: timing,
      ),
    );
    insertRun(lane, run);
    insertEvent(lane.events, StartEvent(startAt, run.seq));
    _starts.push(startAt, state);
    return run;
  }

  @override
  Element<N> element(N node, Pose rest) {
    _checkLive();
    resume();
    final id = _ids++;
    final state = ElementState<N>(
      id: id,
      node: node,
      rest: Pose.of(rest),
      lanes: [LaneState<N>(_main, LaneMode.replace, 0, 0, _full)],
      exit: LaneState<N>('', LaneMode.replace, double.infinity, -1, _full),
      calm: _policy.isReduced,
    );
    assert(() {
      state.debugOnDroppedKeys = (run, keys, {required calm}) =>
          _debugDropped(state, run, keys, calm: calm);
      return true;
    }());
    _elements.add(state);
    _byId[id] = state;
    _history?.addElement(state, _clock.now());
    _emit(ElementCall(_calledAt, id, node, Pose.of(rest)));
    final written = Pose.of(state.rest);
    state.written = written;
    _writer.write(node, written);
    _dirty = true;
    final clock = _clock.base;
    if (_drawing == 0 && clock is FrameAwareClock && clock.midFrame) {
      // Part way through a frame its rest, written above, is all this frame needs from a new
      // element: flushed now, it shows this frame, and the next tick draws it with the rest. A
      // draw of every element instead cost a page that makes many as it builds one draw each.
      _dirty = false;
      _writer.flush();
      _schedule(drawNow: false);
    } else {
      _creating = state;
      try {
        _schedule();
      } finally {
        _creating = null;
      }
    }
    final handle = _ElementHandle<N>(this, state, _OwnWorld<N>(this, state));
    _ownHandles[handle] = true;
    return handle;
  }

  @override
  Element<N> derive(
    N node,
    List<Element<N>> inputs,
    Pose Function(List<Pose> poses) fn,
  ) {
    _checkLive();
    if (inputs.isEmpty) {
      throw RangeError('gerak: derive requires at least one input element');
    }
    resume();
    for (final input in inputs) {
      if (_ownHandles[input] != true) {
        throw RangeError(
          'gerak: derive input ${input.id} is not an element of this engine',
        );
      }
    }
    final now = _clock.now();
    final initialPoses = [
      for (final input in inputs) _world.poseOf(input, now),
    ];
    final handle = element(node, fn(initialPoses));
    handle.run(_derived, _DerivedParams<N>([...inputs], fn));
    final state = _byId[handle.id];
    if (state != null) {
      for (final input in inputs) {
        final inputState = _byId[input.id];
        if (inputState == null) continue;
        (_derivedFrom[inputState] ??= {}).add(state);
      }
    }
    return handle;
  }

  @override
  Value value(double initial, {double? min, double? max, double? give}) {
    final bounds = ValueBounds.of(min: min, max: max, give: give);
    final bounded = bounds?.apply(initial) ?? initial;
    final state = SetValueState(_ids++, bounded, bounds: bounds);
    final handle = _ValueHandle<N>(this, state);
    _values[handle] = state;
    _history?.addValue(state);
    _emit(
      ValueCall(_calledAt, state.id, initial, min: min, max: max, give: give),
    );
    return handle;
  }

  /// From when values keep what they read: a speed looks back 100 ms, a rewind all of its history.
  double _keepValuesFrom(double now) => now - 200 - (_history?.ms ?? 0);

  void _set(SetValueState state, double n, bool jump) {
    resume();
    _failed = null;
    final now = _clock.now();
    final next = state.bounds?.apply(n) ?? n;
    _emit(SetCall(_calledAt, state.id, n, jump));
    _Caught? caught;
    void onError(Object error, StackTrace stack) {
      caught ??= _Caught(error, stack);
    }

    _recover(now, _settleBefore, onError);
    final previous = valueAt(state, now);
    _flingingValues.remove(state);
    setValue(state, now, next, _keepValuesFrom(now), jump);
    final using = _users[state] ?? <ElementState<N>>{};
    if (jump) {
      for (final element in using) {
        _markCut(element);
      }
      for (final child in state.smoothed) {
        for (final element in _users[child] ?? const <Never>{}) {
          _markCut(element);
        }
      }
    }
    _recover(now, () {
      for (final element in using) {
        endValueRuns(element, state, now, previous);
      }
    }, onError);
    final changed = <ElementState<N>>{...using, ..._readers};
    for (final child in state.smoothed) {
      changed.addAll(_users[child] ?? const {});
    }
    for (final element in using) {
      _wake(element);
    }
    for (final child in state.smoothed) {
      for (final element in _users[child] ?? const <Never>{}) {
        _wake(element);
      }
    }
    for (final reader in _readers) {
      reader.awake = true;
    }
    _recover(now, () => _relearn(now, changed), onError);
    _schedule();
    final tracker = _setCrossings[state];
    if (tracker != null) {
      final before = tracker.last;
      tracker.last = next;
      _fireCrossings(tracker.entries, before, next, onError);
    }
    caught?.rethrowIt();
  }

  void _fling(
    SetValueState state, {
    List<double>? points,
    double Function(double projected)? snap,
    double? speed,
    required double rate,
    SpringOptions? spring,
    required double restSpeed,
  }) {
    _failed = null;
    validateFling(
      points: points,
      snap: snap,
      speed: speed,
      rate: rate,
      spring: spring,
      restSpeed: restSpeed,
    );
    resume();
    final now = _clock.now();
    final pointsCopy = points == null
        ? null
        : List<double>.unmodifiable(points);
    _emit(
      FlingCall(
        _calledAt,
        state.id,
        speed: speed,
        rate: rate,
        points: pointsCopy,
        snap: snap,
        spring: spring,
        restSpeed: restSpeed,
      ),
    );
    _Caught? caught;
    void onError(Object error, StackTrace stack) {
      caught ??= _Caught(error, stack);
    }

    _recover(now, _settleBefore, onError);
    final previous = valueAt(state, now);
    final result = flingValue(
      state,
      now,
      _keepValuesFrom(now),
      points: pointsCopy,
      snap: snap,
      speed: speed,
      rate: rate,
      spring: spring,
      restSpeed: restSpeed,
      calm: _policy.isReduced,
    );
    final using = _users[state] ?? <ElementState<N>>{};
    if (result.cut) {
      for (final element in using) {
        _markCut(element);
      }
      for (final child in state.smoothed) {
        for (final element in _users[child] ?? const <Never>{}) {
          _markCut(element);
        }
      }
    }
    _recover(now, () {
      for (final element in using) {
        endValueRuns(element, state, now, previous);
      }
    }, onError);
    final changed = <ElementState<N>>{...using, ..._readers};
    for (final child in state.smoothed) {
      changed.addAll(_users[child] ?? const {});
    }
    for (final element in using) {
      _wake(element);
    }
    for (final child in state.smoothed) {
      for (final element in _users[child] ?? const <Never>{}) {
        _wake(element);
      }
    }
    for (final reader in _readers) {
      reader.awake = true;
    }
    _recover(now, () => _relearn(now, changed), onError);
    if (result.active) {
      _flingingValues.add(state);
    } else {
      _flingingValues.remove(state);
    }
    _schedule();
    if (!result.active) {
      final tracker = _setCrossings[state];
      if (tracker != null) {
        final next = valueAt(state, now);
        final before = tracker.last;
        tracker.last = next;
        _fireCrossings(tracker.entries, before, next, onError);
      }
    }
    caught?.rethrowIt();
  }

  @override
  Signal smooth(
    Value source, {
    double? stiffness,
    double? damping,
    SpringOptions? spring,
  }) {
    final sourceState = _stateOf(source);
    if (sourceState is! SetValueState) {
      throw ArgumentError(
        'gerak: smooth source must be a value, not a smoothed value',
      );
    }
    final k = stiffness ?? spring?.stiffness ?? springStiffness;
    final c = damping ?? spring?.damping ?? springDamping;
    if (!k.isFinite || !(k > 0) || !c.isFinite || !(c > 0)) {
      throw RangeError(
        'gerak: smooth stiffness and damping must be finite and above 0',
      );
    }
    final now = _clock.now();
    final state = SmoothValueState(
      _ids++,
      sourceState,
      now,
      SpringOptions(stiffness: k, damping: c),
    );
    final handle = _SignalHandle(_clock, state);
    _values[handle] = state;
    _history?.addValue(state);
    _emit(SmoothCall(_calledAt, state.id, sourceState.id, k, c));
    return handle;
  }

  @override
  Signal time() => _timeSignal;

  @override
  PausableTime pausableTime({bool running = true, double rate = 1}) {
    _checkRate(rate);
    final now = _clock.now();
    final state = PausableTimeState(_ids++, now, running, rate);
    final handle = _PausableTimeHandle<N>(this, state);
    _values[handle] = state;
    _history?.addValue(state);
    _emit(PausableTimeCall(_calledAt, state.id, running, rate: rate));
    return handle;
  }

  void _checkRate(double rate) {
    if (!rate.isFinite || rate <= 0) {
      throw RangeError.value(
        rate,
        'rate',
        'gerak: a pausable time takes a finite rate above 0; use pause() to stop it',
      );
    }
  }

  void _setRunning(PausableTimeState state, bool running) {
    if (runningAt(state, _clock.now()) != running) resume();
    final now = _clock.now();
    _emit(PauseCall(_calledAt, state.id, running));
    if (runningAt(state, now) == running) return;
    _changeTime(
      state,
      now,
      (keepFrom) => setRunning(state, now, running, keepFrom),
    );
  }

  void _setRate(PausableTimeState state, double rate, double ms) {
    _checkRate(rate);
    if (!ms.isFinite || ms < 0) {
      throw RangeError.value(
        ms,
        'ms',
        'gerak: a rate turns over a finite ms, at least 0',
      );
    }
    resume();
    final now = _clock.now();
    _emit(RateCall(_calledAt, state.id, rate, ms));
    _changeTime(
      state,
      now,
      (keepFrom) => setRate(state, now, rate, ms, keepFrom),
    );
  }

  /// Makes [change] to how [state] goes on from [now], keeping every run on it where it is.
  void _changeTime(
    PausableTimeState state,
    double now,
    void Function(double keepFrom) change,
  ) {
    _failed = null;
    _Caught? caught;
    void onError(Object error, StackTrace stack) {
      caught ??= _Caught(error, stack);
    }

    _recover(now, _settleBefore, onError);
    final using = _users[state] ?? <ElementState<N>>{};
    // The time forgets what it read long ago, so each run on it keeps what it read as it began.
    for (final element in using) {
      fixBases(element, state, now);
    }
    change(_keepValuesFrom(now));
    // Asleep while it was paused, they move again; paused, they are drawn once more and sleep.
    for (final element in using) {
      _wake(element);
    }
    for (final reader in _readers) {
      reader.awake = true;
    }
    _recover(now, () => _relearn(now, {...using, ..._readers}), onError);
    _schedule();
    caught?.rethrowIt();
  }

  @override
  void Function() after(double ms, void Function() fn) {
    if (!ms.isFinite || ms < 0) {
      throw RangeError('gerak: after delay must be finite and at least 0');
    }
    if (disposed) return () {};
    final now = _clock.now();
    final entry = _AfterTimer(now, now + ms, fn);
    _addTimer(entry);
    _schedule(drawNow: false);
    return () {
      _afterTimers.remove(entry);
      _history?.timers.removeWhere((fired) => identical(fired.what, entry));
    };
  }

  @override
  void Function() cue(String name, {double? at, Run<Object?>? run}) {
    if (name.isEmpty) {
      throw ArgumentError.value(
        name,
        'name',
        'gerak: cue name must not be empty',
      );
    }
    if (at != null && !at.isFinite) {
      throw RangeError('gerak: cue at must be finite');
    }
    final ({ElementState<N> element, RunState<N>? runState, int runId})?
    runEntry = run == null ? null : _runHandles[run];
    if (run != null && runEntry == null) {
      throw ArgumentError('gerak: this run was not made by this engine');
    }
    if (disposed) return () {};
    final now = _clock.now();
    _emit(CueCall<N>(_calledAt, name, at: at, run: runEntry?.runId));
    if (run != null) {
      final element = runEntry!.element;
      final runState = runEntry.runState;
      if (runState == null ||
          runState.dropped ||
          !_elements.contains(element)) {
        return () {};
      }
      final status = runStatus(element, runState, now);
      if (status == RunStatus.stopped || status == RunStatus.ended) {
        return () {};
      }
    }
    final pending = _PendingCue<N>(
      name: name,
      made: now,
      fireAt: at ?? (run == null ? now : null),
      run: run,
      element: runEntry?.element,
      runState: runEntry?.runState,
    );
    _pendingCues.add(pending);
    _schedule();
    return () {
      _pendingCues.remove(pending);
      _history?.cues.removeWhere((fired) => identical(fired.what, pending));
    };
  }

  @override
  void Function() onCue(void Function(CueEvent event) listener) {
    if (disposed) return () {};
    _cueListeners.add(listener);
    return () {
      _cueListeners.remove(listener);
    };
  }

  @override
  EngineStats stats() {
    final now = _clock.now();
    var awake = 0;
    var active = 0;
    for (final element in _elements) {
      if (element.awake) awake += 1;
      for (final lane in lanesInOrder(element)) {
        for (final run in lane.runs) {
          if (run.dropped) continue;
          final status = runStatus(element, run, now);
          if (status == RunStatus.running || status == RunStatus.waiting) {
            active += 1;
          }
        }
      }
    }
    return EngineStats(
      awakeElements: awake,
      totalElements: _elements.length,
      activeRuns: active,
      writesLastTick: _writesLastTick,
      tickCount: _tickCount,
      lastTickAt: _lastTickAt,
    );
  }

  List<RunInfo> _runsOf(ElementState<N> state, double now) {
    if (!_elements.contains(state)) return const [];
    final held = [
      for (final lane in lanesInOrder(state))
        for (final run in lane.runs)
          if (!run.dropped) run,
    ]..sort((a, b) => a.seq.compareTo(b.seq));
    return [
      for (final run in held)
        RunInfo(
          lane: run.lane.name,
          move: run.move,
          at: run.startAt,
          state: runStatus(state, run, now),
        ),
    ];
  }

  ElementInspection<N> _inspectState(ElementState<N> state) {
    if (!_elements.contains(state)) {
      return ElementInspection<N>(
        id: state.id,
        node: state.node,
        pose: Pose.of(state.written ?? state.rest),
        speeds: const {},
        lanes: const [],
        runs: const [],
        awake: false,
        leaving: state.removeAt != null,
      );
    }
    final now = _clock.now();
    final Pose pose;
    try {
      pose = compose(state, now);
    } on RangeError {
      return ElementInspection<N>(
        id: state.id,
        node: state.node,
        pose: Pose.of(state.written ?? state.rest),
        speeds: elementSpeeds(state, now),
        lanes: inspectLanes(state, now),
        runs: _runsOf(state, now),
        awake: state.awake,
        leaving: state.removeAt != null,
      );
    }
    return ElementInspection<N>(
      id: state.id,
      node: state.node,
      pose: pose,
      speeds: elementSpeeds(state, now),
      lanes: inspectLanes(state, now),
      runs: _runsOf(state, now),
      awake: state.awake,
      leaving: state.removeAt != null,
    );
  }

  @override
  List<ElementInspection<N>> inspectAll() => [
    for (final state in _elements) _inspectState(state),
  ];

  @override
  ElementInspection<N>? inspectNode(Object? node) {
    for (final state in _elements) {
      if (identical(state.node, node) || state.node == node) {
        return _inspectState(state);
      }
    }
    return null;
  }

  @override
  void Function() onCall(void Function(Call<N> call) listener) {
    _listeners.add(listener);
    return () {
      _listeners.remove(listener);
    };
  }
}

final class _SignalHandle implements Signal {
  final Clock _clock;
  final ValueState _state;
  const _SignalHandle(this._clock, this._state);

  @override
  double get current => valueAt(_state, _clock.now());

  @override
  double get speed => speedAt(_state, _clock.now());
}

final class _ValueHandle<N> implements Value {
  final _Engine<N> _engine;
  final SetValueState _state;
  const _ValueHandle(this._engine, this._state);

  @override
  double get current => valueAt(_state, _engine._clock.now());

  @override
  double get speed => speedAt(_state, _engine._clock.now());

  @override
  ValueMotionState get motionState =>
      motionStateAt(_state, _engine._clock.now());

  @override
  void set(double n, {bool jump = false}) => _engine._set(_state, n, jump);

  @override
  void flingTo({
    List<double>? points,
    double Function(double projected)? snap,
    double? speed,
    double rate = decayRateNormal,
    SpringOptions? spring,
    double restSpeed = decayRestSpeed,
  }) => _engine._fling(
    _state,
    points: points,
    snap: snap,
    speed: speed,
    rate: rate,
    spring: spring,
    restSpeed: restSpeed,
  );
}

final class _ElementSignal<N> implements Signal {
  final _Engine<N> _engine;
  final ElementState<N> _state;
  final String _key;
  const _ElementSignal(this._engine, this._state, this._key);

  @override
  double get current {
    if (_engine._elements.contains(_state)) {
      return compose(_state, _engine._clock.now())[_key] ?? identity(_key);
    }
    return _state.written?[_key] ?? identity(_key);
  }

  @override
  double get speed {
    if (!_engine._elements.contains(_state)) return 0.0;
    final now = _engine._clock.now();
    final cur = compose(_state, now)[_key] ?? identity(_key);
    final prev =
        withSample(now, () => compose(_state, now - 1))[_key] ?? identity(_key);
    return (cur - prev) * 1000;
  }
}

final class _PausableTimeHandle<N> implements PausableTime {
  final _Engine<N> _engine;
  final PausableTimeState _state;
  const _PausableTimeHandle(this._engine, this._state);

  @override
  double get current => readingAt(_state, _engine._clock.now());

  @override
  double get speed => speedAt(_state, _engine._clock.now());

  @override
  bool get running => runningAt(_state, _engine._clock.now());

  @override
  void pause() => _engine._setRunning(_state, false);

  @override
  void resume() => _engine._setRunning(_state, true);

  @override
  double get rate => rateAt(_state, _engine._clock.now());

  @override
  void setRate(double rate, {double ms = 0}) =>
      _engine._setRate(_state, rate, ms);
}

final class _ElementHandle<N> implements Element<N> {
  final _Engine<N> _engine;
  final ElementState<N> _state;
  final World _own;
  final Map<String, _ElementSignal<N>> _signals = {};

  _ElementHandle(this._engine, this._state, this._own);

  @override
  int get id => _state.id;

  @override
  N get node => _state.node;

  bool _live() =>
      _engine._elements.contains(_state) &&
      !_engine._removedBy(_state, _engine._clock.now());

  @override
  void lane(
    String name, {
    required LaneMode mode,
    double? order,
    double? weight,
    Signal? weightBy,
  }) {
    final engine = _engine;
    engine
      ..resume()
      .._failed = null;
    if (weight != null && weightBy != null) {
      throw ArgumentError('gerak: a lane takes weight or weightBy, not both');
    }
    final LaneWeight? laneWeight = weight != null
        ? FixedLaneWeight(weight)
        : weightBy != null
        ? ValueLaneWeight(engine._weightState(weightBy))
        : null;
    engine._emit(
      LaneCall(
        engine._calledAt,
        id,
        name,
        mode,
        order,
        engine._weightCall(laneWeight),
      ),
    );
    if (!_live()) return;
    final now = engine._settleBefore();
    engine
      .._remember(_state, now)
      .._wake(_state);
    engine._declare(_state, name, mode, order, laneWeight);
    if (laneWeight is ValueLaneWeight) engine._use(_state, laneWeight.value);
    engine._relearn(now, engine._around(_state));
    engine._schedule();
  }

  @override
  void release(String name, {required double ms, double? at}) {
    final engine = _engine;
    engine
      ..resume()
      .._failed = null;
    engine._emit(ReleaseCall(engine._calledAt, id, name, ms, at));
    final lane = engine._laneNamed(_state, name);
    if (!_live() || lane == null) return;
    final now = engine._settleBefore();
    engine
      .._remember(_state, now)
      .._wake(_state);
    final from = math.max(at ?? now, now);
    insertEvent(lane.events, ReleaseEvent(from, ms, engine._seq++));
    engine._relearn(now, engine._around(_state));
    engine._schedule();
  }

  @override
  Run<P> run<P>(
    Move<P> move,
    P params, {
    String? lane,
    double? at,
    Signal? time,
  }) {
    final engine = _engine;
    engine
      ..resume()
      .._failed = null;
    final timeState = time == null ? null : engine._stateOf(time);
    final runId = engine._ids++;
    final laneName = lane ?? _main;
    final bound = _BoundMove<P>(move, params).use;
    engine._emit(
      RunCall(engine._calledAt, id, runId, laneName, at, timeState?.id, bound),
    );
    RunState<N>? runState;
    if (_live()) {
      final now = engine._settleBefore();
      engine._remember(_state, now);
      final laneState =
          engine._laneNamed(_state, laneName) ??
          engine._declare(_state, laneName, LaneMode.add, null, null);
      final pastAllowed =
          at != null &&
          at < now &&
          timeState == null &&
          !_state.drawn &&
          laneState.runs.isEmpty &&
          laneState.events.isEmpty;
      final startAt = pastAllowed ? at : math.max(at ?? now, now);
      engine._wake(_state);
      final made = engine._begin(
        _state,
        laneState,
        runId,
        (t, start) => move(t, start, params, _own),
        startAt,
        timeState,
        move.name,
        holds: move.holds,
        cuts: move.cuts,
        timing: (start) => move.timing(start, params),
      );
      if (timeState != null) engine._use(_state, timeState);
      try {
        engine._relearn(pastAllowed ? startAt : now, engine._around(_state));
      } catch (_) {
        _drop(made);
        engine._relearn(now, engine._around(_state));
        rethrow;
      }
      engine._schedule();
      runState = made;
    } else {
      assert(() {
        engine._debugRunOnLeaving(_state, move.name);
        return true;
      }());
    }
    final handle = _RunHandle<N, P>(this, move, runId, runState);
    engine._runHandles[handle] = (
      element: _state,
      runState: runState,
      runId: runId,
    );
    return handle;
  }

  @override
  void set(Pose pose, {String? lane}) {
    final copy = Pose.of(pose);
    for (final MapEntry(:key, :value) in copy.entries) {
      if (!value.isFinite) {
        throw RangeError('gerak: set $key must be finite');
      }
    }
    final engine = _engine;
    engine
      ..resume()
      .._failed = null;
    engine._emit(CutCall(engine._calledAt, id));
    if (_live()) {
      engine._wake(_state);
      engine._markCut(_state);
    }
    run(_holdPose, copy, lane: lane);
  }

  @override
  void cut() {
    final engine = _engine..resume();
    engine._emit(CutCall(engine._calledAt, id));
    if (!_live()) return;
    engine._markCut(_state);
    engine._schedule();
  }

  @override
  List<RunInfo> runs() => _engine._runsOf(_state, _engine._clock.now());

  @override
  List<LaneInfo> lanes() {
    if (!_engine._elements.contains(_state)) return const [];
    return inspectLanes(_state, _engine._clock.now());
  }

  @override
  Pose speeds() {
    if (!_engine._elements.contains(_state)) return const {};
    return elementSpeeds(_state, _engine._clock.now());
  }

  @override
  ElementInspection<N> inspect() => _engine._inspectState(_state);

  @override
  Signal signal(String key) => _signals.putIfAbsent(key, () {
    final created = _ElementSignal<N>(_engine, _state, key);
    _engine._elementSignals[created] = (element: _state, key: key);
    return created;
  });

  @override
  void stop({String? lane, bool waiting = false}) {
    _engine.resume();
    final now = _engine._clock.now();
    for (final state in lanesInOrder(_state)) {
      if (lane != null && state.name != lane) continue;
      // An exit that waits is called off by stay, which keeps the element too.
      if (waiting && identical(state, _state.exit)) continue;
      for (final run in [...state.runs]) {
        if (run.dropped || (waiting && run.startAt <= now)) continue;
        _RunHandle<N, Object?>(this, _noMove, run.id, run).stop();
      }
    }
  }

  @override
  void remove({double? at, bool now = false}) {
    if (now && _engine._elements.contains(_state) && _state.removeAt != null) {
      _cutShort();
      return;
    }
    _remove(null, null, null, at);
  }

  /// Ends an exit already playing: the element goes on the next draw.
  void _cutShort() {
    final engine = _engine;
    engine
      ..resume()
      .._failed = null;
    engine._emit(RemoveCall(engine._calledAt, id, null, null, now: true));
    final now = engine._settleBefore();
    engine
      .._remember(_state, now)
      .._wake(_state);
    for (final run in [..._state.exit.runs]) {
      _drop(run);
    }
    _state.removeAt = math.min(_state.removeAt!, now);
    engine._relearn(now, engine._around(_state));
    engine._schedule(drawNow: false);
  }

  @override
  void removeWith<P>(Move<P> exit, P params, {double? at}) {
    final bound = _BoundMove<P>(exit, params).use;
    _remove(bound, (t, start) => exit(t, start, params, _own), exit, at);
  }

  void _remove(Bound? bound, Step? step, Move<Object?>? exit, double? at) {
    final engine = _engine;
    engine
      ..resume()
      .._failed = null;
    engine._emit(RemoveCall(engine._calledAt, id, bound, at));
    if (!_live() || _state.removeAt != null) return;
    final now = engine._settleBefore();
    engine
      .._remember(_state, now)
      .._wake(_state);
    final from = math.max(at ?? now, now);
    final exitRun = step == null || exit == null
        ? null
        : engine._begin(
            _state,
            _state.exit,
            engine._ids++,
            step,
            from,
            null,
            exit.name,
            holds: exit.holds,
          );
    _state.removeAt = from;
    try {
      engine._relearn(now, engine._around(_state));
    } catch (_) {
      if (exitRun != null) _drop(exitRun);
      _state.removeAt = null;
      engine._relearn(now, engine._around(_state));
      rethrow;
    }
    if (step != null && from <= now && !_state.notifiedLeaving) {
      _state.notifiedLeaving = true;
      if (!engine.disposed) engine._writer.leaving(_state.node);
    }
    // Often called as a widget is disposed, when Flutter takes no rebuilds: nothing it shows needs
    // this frame, so the exit starts on the next tick.
    engine._schedule(drawNow: false);
  }

  @override
  bool stay() {
    final engine = _engine;
    engine
      ..resume()
      .._failed = null;
    engine._emit(StayCall(engine._calledAt, id));
    if (!engine._elements.contains(_state)) return false;
    if (_state.removeAt == null) return true;
    final now = engine._settleBefore();
    final after = _afterExit(now);
    engine
      .._remember(_state, now)
      .._wake(_state);
    for (final run in [..._state.exit.runs]) {
      _drop(run);
    }
    _state.removeAt = null;
    if (after != null) {
      engine._begin(
        _state,
        engine._laneNamed(_state, _main)!,
        engine._ids++,
        after,
        now,
        null,
        'stay',
        holds: (_) => false,
      );
    }
    engine._relearn(now, engine._around(_state));
    if (_state.notifiedLeaving) {
      _state.notifiedLeaving = false;
      // Taken out and put back, a node that was leaving is in place again.
      if (!engine.disposed) {
        engine._writer.detach(_state.node, keep: true);
        engine._writer.write(_state.node, _state.written ?? _state.rest);
      }
      engine._dirty = true;
    }
    engine._schedule();
    return true;
  }

  /// What the main lane shows once the exit is gone: where the exit has what it moves, and for one
  /// ms on from there at its speed, so that a run started at [now] learns it. Null if the exit moves
  /// nothing yet.
  Step? _afterExit(double now) {
    final moved = {
      for (final run in _state.exit.runs)
        if (run.startAt <= now) ...claims(_state, run, now),
    };
    if (moved.isEmpty) return null;
    final main = _engine._laneNamed(_state, _main)!;
    final speed = elementSpeeds(_state, now);
    final pose = compose(_state, now)
      ..removeWhere((key, _) => !moved.contains(key));
    final next = pose.map(
      (key, value) => MapEntry(key, value + (speed[key] ?? 0) / 1000),
    );
    final from = shareOf(_state, main, pose, now);
    final to = shareOf(_state, main, next, now + 1);
    return (t, _) => t > 1
        ? null
        : from.map(
            (key, value) => MapEntry(key, mix(value, to[key] ?? value, t)),
          );
  }
}

/// A move with its params, for a [Bound] that hands both to a generic callback. A class rather than
/// a closure inside `run` and `removeWith`, because dart2js crashes on that closure, so nothing
/// built on gerak could be compiled for the web.
final class _BoundMove<P> {
  final Move<P> _move;
  final P _params;

  const _BoundMove(this._move, this._params);

  R use<R>(R Function<Q>(Move<Q> move, Q params) callback) =>
      callback<P>(_move, _params);
}

// Stands for the move of a run that is only being stopped.
final _noMove = Move<Object?>((_, _, _, _) => null);

final class _RunHandle<N, P> implements Run<P> {
  final _ElementHandle<N> _element;
  final Move<P> _move;
  final int _runId;
  final RunState<N>? _runState;

  const _RunHandle(this._element, this._move, this._runId, this._runState);

  MoveTiming? _timing() {
    final runState = _runState;
    if (runState == null ||
        runState.dropped ||
        !_element._live() ||
        runState.time != null ||
        runState.segments.isEmpty) {
      return null;
    }
    final now = _element._engine._clock.now();
    final lastIndex = runState.segments.length - 1;
    final last = runState.segments[lastIndex];
    switch (last) {
      case StopSegment():
        return null;
      case MoveSegment(:final from, :final timing):
        if (timing == null || from > now) return null;
        final learned = learn(_element._state, runState, lastIndex);
        final rel = timing(learned.start);
        if (rel == null) return null;
        return (lands: from + rel.lands, settles: from + rel.settles);
    }
  }

  @override
  double? get lands => _timing()?.lands;

  @override
  double? get settles => _timing()?.settles;

  @override
  void change(P next) {
    final engine = _element._engine;
    final state = _element._state;
    engine
      ..resume()
      .._failed = null;
    engine._emit(ChangeCall(engine._calledAt, _runId, next));
    final runState = _runState;
    if (runState == null || runState.dropped || !_element._live()) return;
    final now = engine._settleBefore();
    engine
      .._remember(state, now)
      .._wake(state);
    final saved = [...runState.segments];
    final step = engine._guard(
      runState,
      engine._stepOn(
        runState.time,
        (t, start) => _move(t, start, next, _element._own),
      ),
    );
    MoveTiming? nextTiming(Start start) => _move.timing(start, next);
    if (now < runState.startAt) {
      runState.segments = [
        MoveSegment(
          runState.startAt,
          step,
          holds: _move.holds,
          cuts: _move.cuts,
          timing: nextTiming,
        ),
      ];
      runState.lastEvalTime = null;
      engine._starts.push(runState.startAt, state);
    } else if (takenOver(state, runState, now)) {
      return;
    } else {
      runState.segments.add(
        MoveSegment(
          now,
          step,
          holds: _move.holds,
          cuts: _move.cuts,
          timing: nextTiming,
        ),
      );
      runState.lastEvalTime = null;
      engine._starts.push(now, state);
    }
    try {
      engine._relearn(now, engine._around(state));
    } catch (_) {
      runState.segments = saved;
      engine._relearn(now, engine._around(state));
      rethrow;
    }
    engine._schedule();
  }

  @override
  void stop() {
    final engine = _element._engine;
    final state = _element._state;
    engine
      ..resume()
      .._failed = null;
    engine._emit(StopCall(engine._calledAt, _runId));
    final runState = _runState;
    if (runState == null || runState.dropped || !_element._live()) return;
    final now = engine._settleBefore();
    engine
      .._remember(state, now)
      .._wake(state);
    if (now < runState.startAt) {
      _drop(runState);
    } else if (takenOver(state, runState, now)) {
      return;
    } else {
      runState.segments.add(StopSegment(now));
      runState.lastEvalTime = null;
      engine._starts.push(now, state);
    }
    engine._relearn(now, engine._around(state));
    engine._schedule();
  }
}
