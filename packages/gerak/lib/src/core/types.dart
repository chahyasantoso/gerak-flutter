import '../moves/math/decay.dart' show decayRateNormal, decayRestSpeed;
import '../moves/math/spring.dart' show SpringOptions;

/// A number per property: x, y, rotate, scale, opacity or any custom name, as an offset from layout.
typedef Pose = Map<String, double>;

/// How a lane combines with what is below it.
enum LaneMode { replace, add }

/// Whether an engine runs full motion or honours a reduced-motion preference.
enum MotionPolicy {
  /// Runs every move in full.
  full,

  /// Honours reduced motion: spatial moves settle at once and ambient motion rests.
  reduced;

  /// Whether this policy reduces motion.
  bool get isReduced => switch (this) {
    MotionPolicy.full => false,
    MotionPolicy.reduced => true,
  };
}

/// When a run began (clock ms), the pose it began from, and the speed there in units per second.
final class Start {
  /// Clock ms the run began at.
  final double at;

  /// Every key the move returns; one nothing has written is its identity (1 for scales and opacity, else 0).
  final Pose pose;

  /// Speed of each key in [pose] at [at], in units per second.
  final Pose speed;

  /// The mode of the run's lane: an `add` lane's pose is an offset whose neutral is each key's identity.
  final LaneMode mode;

  /// Whether the engine's [MotionPolicy] reduces motion for this segment.
  final bool calm;

  /// Creates the start state for a segment at [at] with [pose], [speed], [mode] and [calm].
  const Start({
    required this.at,
    required this.pose,
    required this.speed,
    required this.mode,
    this.calm = false,
  });
}

/// Anything with an engine id, such as an [Element].
abstract interface class Identified {
  /// The engine's id for this element, unique within its engine.
  int get id;
}

/// What a move may read beyond its own run: other elements, by the engine that runs it.
abstract interface class World {
  /// The pose [element] shows at clock time [time]. Throws for a time older than the engine keeps.
  Pose poseOf(Identified element, double time);
}

/// Relative landing and perceptual settling durations in ms from a segment's start.
typedef MoveTiming = ({double lands, double settles});

/// Computes relative landing and settling durations in ms for a move given [start] and [params],
/// or null if the move has no finite timing.
typedef MoveTimingFn<P> = MoveTiming? Function(Start start, P params);

/// The function a [Move] runs: pure in its own time [t] in ms, returning null once the run is finished.
typedef MoveFn<P> = Pose? Function(
  double t,
  Start start,
  P params,
  World world,
);

/// A named move: [element.run] calls it with the run's own time; `runs()` lists it by [name].
base class Move<P> {
  final MoveFn<P> _fn;
  final MoveTimingFn<P>? _timing;
  final bool Function(Start start)? _holds;

  /// The move's name as `runs()` lists it.
  final String name;

  /// Whether it jumps on purpose: when its first pose is somewhere else than the element was, the
  /// element is marked as cut there, so that the checks don't report the jump.
  final bool cuts;

  /// Creates a named move with optional [timing] metadata, and [holds] for one that can hold still
  /// without ending.
  const Move(
    this._fn, {
    this.name = 'anonymous',
    this.cuts = false,
    this._timing,
    this._holds,
  });

  /// Runs the move at its own time [t] in ms; null once it is finished.
  Pose? call(double t, Start start, P params, World world) =>
      _fn(t, start, params, world);

  /// Relative landing and settling durations in ms for [start] and [params], or null if unknown.
  MoveTiming? timing(Start start, P params) => _timing?.call(start, params);

  /// Whether a run from [start] holds one pose for as long as it runs, as a [loop] does under
  /// reduced motion: the engine then rests, where a move that never returns null would keep it
  /// drawing.
  bool holds(Start start) => _holds?.call(start) ?? false;
}

/// Where the engine reads time and asks for frames: [FrameClock] in Flutter, [ManualClock] in
/// tests.
abstract interface class Clock {
  /// Time now, in ms.
  double now();

  /// Calls [tick] once, at the next frame.
  void schedule(void Function() tick);
}

/// A [Clock] that can tell when a frame is part way drawn: its tick time has come, but the frame
/// is not yet on screen. A change made then (a run started while widgets build, a value a route's
/// ticker sets after the engine's tick) is drawn at once, so this frame shows it rather than the
/// next one; one made during a draw, as by a watcher the tick calls, is drawn before that draw
/// returns. [FrameClock] in Flutter is one; a clock that wraps another should pass it on.
abstract interface class FrameAwareClock implements Clock {
  /// Whether a frame is being drawn now, so a change should be written at once.
  bool get midFrame;
}

/// A [FrameAwareClock] that can put a mid-frame draw off to later in the same frame, so changes
/// made one after another (a route's ticker setting several values, say) are drawn once, together,
/// instead of once each. [FrameClock] in Flutter is one: it holds the changes the frame's tickers
/// make and draws them after the tickers, before the frame builds.
abstract interface class HoldingFrameClock implements FrameAwareClock {
  /// Calls [draw] once later in this frame, before anything shows the nodes it writes, and
  /// returns true. Returns false when the frame is past that point (while it builds, say), so the
  /// change is drawn at once instead.
  bool holdDraw(void Function() draw);
}

/// How a pose reaches the screen. [cut], [flush] and [dispose] do nothing unless a writer needs them.
abstract class Writer<N> {
  /// Shows [pose] on [node]: the engine calls it for each element that changed this frame.
  void write(N node, Pose pose);

  /// The next write of [node] is a cut: a jump on purpose, not a step of the motion.
  void cut(N node) {}

  /// Called once when an element's exit run begins (e.g. `removeWith`), so writers can drop
  /// hit-testing and semantics immediately while it remains visible.
  void leaving(N node) {}

  /// With [keep], the writer takes the node out but keeps its place, so a later [write] puts it back there.
  void detach(N node, {bool keep = false});

  /// Called once after a frame's writes, for writers that draw in one go.
  void flush() {}

  /// Frees every kept place and forgets every node; a write after it throws.
  void dispose() {}

  /// Whether [dispose] was called. An engine whose writer is disposed stops writing to it and
  /// draws no more, so a writer that keeps this flag can be disposed in any order. A writer
  /// that throws after [dispose] should override it.
  bool get disposed => false;
}

/// A number that changes over time, read at the clock's now.
abstract interface class Signal {
  /// The number now.
  double get current;

  /// Rate of change in units per second at now.
  double get speed;
}

/// How a [Value] or smoothed [Signal] is currently moving.
sealed class ValueMotionState {
  /// Base constructor for [ValueMotionState] variants.
  const ValueMotionState();
}

/// The value is resting at its last manually set or settled number.
final class ManualValue extends ValueMotionState {
  /// Creates a resting manual motion state.
  const ManualValue();
}

/// The value is coasting or snapping from a [Value.flingTo] call.
final class FlingValue extends ValueMotionState {
  /// Clock ms when the fling started.
  final double at;

  /// Final target number the fling will settle on.
  final double to;

  /// Clock ms when the fling lands on [to].
  final double lands;

  /// Creates an active fling motion state.
  const FlingValue({required this.at, required this.to, required this.lands});
}

/// A smoothed signal springing toward [to], landing at clock ms [lands].
final class SmoothValue extends ValueMotionState {
  /// Target number the smoothed signal is springing toward.
  final double to;

  /// Clock ms when the smoothed signal lands on [to].
  final double lands;

  /// Creates a smoothed motion state.
  const SmoothValue({required this.to, required this.lands});
}

/// A number the app sets.
abstract interface class Value implements Signal {
  /// How this value is currently moving: resting ([ManualValue]) or flinging ([FlingValue]).
  ValueMotionState get motionState;

  /// Sets the number to [n]. A smoothed value springs after it; with [jump] it and every follower
  /// land at once and elements that use it are cut.
  void set(double n, {bool jump = false});

  /// Flings the value from its current position and velocity, optionally snapping to [points] or
  /// via [snap], or coasting under exponential drag at [rate] until [restSpeed].
  ///
  /// Throws an [ArgumentError] if both [points] and [snap] are provided.
  void flingTo({
    List<double>? points,
    double Function(double projected)? snap,
    double? speed,
    double rate = decayRateNormal,
    SpringOptions? spring,
    double restSpeed = decayRestSpeed,
  });
}

/// A time the app can pause: the ms that have passed on the engine's clock while it ran, from 0
/// where [Engine.pausableTime] made it. A run on it moves only while it runs, so a paused run holds
/// its pose and goes on from there, at the speed it had, when the time resumes.
abstract interface class PausableTime implements Signal {
  /// Whether the time runs now.
  bool get running;

  /// Stops the time now, holding every run on it where it is. Does nothing when it is paused.
  void pause();

  /// Starts the time again now, from what it read when it was paused. Does nothing when it runs.
  void resume();

  /// The ms it passes for each ms of the clock: 1 keeps step with it, 0.25 is slow motion at a
  /// quarter of the speed. While it is paused, the rate it goes on at.
  double get rate;

  /// Slows the time down or speeds it up to [rate], above 0, from now on: at once, or turning to it
  /// evenly over [ms] of the clock. Every run on it goes on from where it is.
  ///
  /// A run started on it carries its speed over, whatever the rate; pause it to stop it.
  void setRate(double rate, {double ms = 0});
}

/// A move running on an element: change its params, or stop it.
abstract interface class Run<P> {
  /// Clock ms when this run lands, or null if waiting (`at > now`), stopped, dropped, the element
  /// was removed, driven by a [Value] or [PausableTime], or the move lacks timing metadata.
  ///
  /// Recomputed after [change].
  double? get lands;

  /// Clock ms when this run perceptually settles, or null if waiting (`at > now`), stopped,
  /// dropped, the element was removed, driven by a [Value] or [PausableTime], or the move lacks
  /// timing metadata.
  ///
  /// Recomputed after [change].
  double? get settles;

  /// Changes the run's params from now on; the move picks up from where and how fast it is.
  void change(P params);

  /// Stops the run where it is; its lane keeps the pose it reached.
  void stop();
}

/// Where a held run is: before its `at`, moving, past its move's `null`, or stopped.
enum RunStatus { waiting, running, ended, stopped }

/// A run as [Element.runs] lists it.
final class RunInfo {
  /// The lane the run is in.
  final String lane;

  /// The move's name, or "anonymous".
  final String move;

  /// The clock time the run starts at.
  final double at;

  /// Where the run is now.
  final RunStatus state;

  const RunInfo({
    required this.lane,
    required this.move,
    required this.at,
    required this.state,
  });

  @override
  String toString() => 'RunInfo($lane, $move, $at, ${state.name})';
}

/// An event fired by [Engine.cue] and delivered to [Engine.onCue] listeners.
sealed class CueEvent {
  /// Clock ms when the cue fired.
  final double at;

  /// The cue's name.
  final String name;

  /// Creates a cue event at [at] with [name].
  const CueEvent({required this.at, required this.name});
}

/// A cue scheduled by time or fired immediately without binding to a [Run].
final class TimedCue extends CueEvent {
  /// Creates a timed cue event at [at] with [name].
  const TimedCue({required super.at, required super.name});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TimedCue && other.at == at && other.name == name;

  @override
  int get hashCode => Object.hash(at, name);

  @override
  String toString() => 'TimedCue(at: $at, name: $name)';
}

/// A cue bound to a specific [Run], firing unless that run is cancelled before the cue fires.
final class RunCue extends CueEvent {
  /// The bound run's engine id.
  final int runId;

  /// The bound run's move name.
  final String move;

  /// Creates a run-bound cue event at [at] with [name], [runId] and [move].
  const RunCue({
    required super.at,
    required super.name,
    required this.runId,
    required this.move,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RunCue &&
          other.at == at &&
          other.name == name &&
          other.runId == runId &&
          other.move == move;

  @override
  int get hashCode => Object.hash(at, name, runId, move);

  @override
  String toString() =>
      'RunCue(at: $at, name: $name, runId: $runId, move: $move)';
}

/// A point-in-time snapshot of engine activity and write counts.
final class EngineStats {
  /// Number of live elements currently awake.
  final int awakeElements;

  /// Total number of live elements managed by the engine.
  final int totalElements;

  /// Number of non-dropped runs currently waiting or running across live elements.
  final int activeRuns;

  /// Number of writer writes performed during the last tick.
  final int writesLastTick;

  /// Total number of ticks drawn by the engine.
  final int tickCount;

  /// Clock ms of the most recent tick.
  final double lastTickAt;

  /// Creates an [EngineStats] snapshot.
  const EngineStats({
    required this.awakeElements,
    required this.totalElements,
    required this.activeRuns,
    required this.writesLastTick,
    required this.tickCount,
    required this.lastTickAt,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EngineStats &&
          other.awakeElements == awakeElements &&
          other.totalElements == totalElements &&
          other.activeRuns == activeRuns &&
          other.writesLastTick == writesLastTick &&
          other.tickCount == tickCount &&
          other.lastTickAt == lastTickAt;

  @override
  int get hashCode => Object.hash(
    awakeElements,
    totalElements,
    activeRuns,
    writesLastTick,
    tickCount,
    lastTickAt,
  );

  @override
  String toString() =>
      'EngineStats(awakeElements: $awakeElements, '
      'totalElements: $totalElements, activeRuns: $activeRuns, '
      'writesLastTick: $writesLastTick, tickCount: $tickCount, '
      'lastTickAt: $lastTickAt)';
}

/// Inspection snapshot of a single lane on an element.
final class LaneInfo {
  /// The lane's name (empty string for the internal exit lane).
  final String name;

  /// How the lane combines with lanes below it.
  final LaneMode mode;

  /// Stacking order of the lane.
  final double order;

  /// Effective clamped weight of the lane in `[0, 1]` at inspection time.
  final double weight;

  /// The lane's own pose at inspection time.
  final Pose pose;

  /// Creates a [LaneInfo] snapshot.
  const LaneInfo({
    required this.name,
    required this.mode,
    required this.order,
    required this.weight,
    required this.pose,
  });

  @override
  String toString() =>
      'LaneInfo(name: $name, mode: ${mode.name}, order: $order, '
      'weight: $weight, pose: $pose)';
}

/// Complete inspection snapshot of an [Element] at the engine's current clock time.
final class ElementInspection<N> {
  /// The element's engine id.
  final int id;

  /// The node bound to this element.
  final N node;

  /// The element's composed pose at inspection time.
  final Pose pose;

  /// Approximate velocity of each property in units per second at inspection time.
  final Pose speeds;

  /// Snapshots of the element's lanes in stacking order.
  final List<LaneInfo> lanes;

  /// The element's held runs, oldest first.
  final List<RunInfo> runs;

  /// Whether the element is currently awake.
  final bool awake;

  /// Whether the element is leaving (scheduled for removal).
  final bool leaving;

  /// Creates an [ElementInspection] snapshot.
  const ElementInspection({
    required this.id,
    required this.node,
    required this.pose,
    required this.speeds,
    required this.lanes,
    required this.runs,
    required this.awake,
    required this.leaving,
  });

  @override
  String toString() =>
      'ElementInspection(id: $id, node: $node, pose: $pose, '
      'speeds: $speeds, lanes: $lanes, runs: $runs, '
      'awake: $awake, leaving: $leaving)';
}

/// Non-generic inspection and debug surface implemented by every [Engine].
abstract interface class InspectableEngine {
  /// Whether the engine runs full or reduced motion; changing it updates live runs at once.
  MotionPolicy get policy;

  /// Sets the engine's [MotionPolicy], recording a [PolicyCall] and updating live runs.
  set policy(MotionPolicy value);

  /// Whether [Engine.dispose] was called, or the engine stopped because its writer was disposed.
  bool get disposed;

  /// When true, ticks and draws are suppressed until unfrozen.
  bool get debugFrozen;

  /// Freezes or unfreezes ticks and draws for debugging and inspection.
  set debugFrozen(bool value);

  /// Point-in-time snapshot of element, run, write, and tick statistics.
  EngineStats stats();

  /// Inspection snapshots of all live elements in the engine.
  List<ElementInspection<Object?>> inspectAll();

  /// Inspection snapshot for the live element bound to [node], or null if not found.
  ElementInspection<Object?>? inspectNode(Object? node);
}

/// Keys that a move returned before and now leaves out, told in debug builds through
/// [EngineObserver.onDroppedKeys].
///
/// The engine can't tell what such a key should be: it goes back to what lies under the run, such as
/// the element's rest pose, or stays where it last was. A move that returns fewer keys when
/// [Start.calm] is true does this when reduced motion is switched on while it runs.
final class DroppedKeys {
  /// The node the move moves.
  final Object? node;

  /// The move's name, or "anonymous".
  final String move;

  /// The keys it left out.
  final Set<String> keys;

  /// Whether the move ran under reduced motion then.
  final bool calm;

  /// Creates a [DroppedKeys].
  const DroppedKeys({
    required this.node,
    required this.move,
    required this.keys,
    required this.calm,
  });

  @override
  String toString() =>
      'the move "$move" on $node stopped returning ${keys.join(', ')}'
      '${calm ? ' under reduced motion' : ''}; '
      'return the same keys every time, also when calm';
}

/// Global debug hook notified of engine lifecycle, cue events, and ticks.
abstract class EngineObserver {
  /// Optional global observer invoked by engines when set; null by default.
  static EngineObserver? debugObserver;

  /// Creates an [EngineObserver].
  const EngineObserver();

  /// Called when an engine is created.
  void onEngineCreated(InspectableEngine engine) {}

  /// Called when an engine is disposed.
  void onEngineDisposed(InspectableEngine engine) {}

  /// Called whenever a cue fires on [engine].
  void onCue(InspectableEngine engine, CueEvent event) {}

  /// Called in debug builds when a move stops returning a key it returned before.
  void onDroppedKeys(InspectableEngine engine, DroppedKeys dropped) {}

  /// Called at the end of each tick drawn by [engine].
  void onTick(InspectableEngine engine, double now, EngineStats stats) {}
}

/// A node the engine moves: its lanes, runs and removal. [Engine.element] makes one.
abstract interface class Element<N> implements Identified {
  /// The node this element moves, as the app gave it.
  N get node;

  /// Declares or changes a lane. Its weight is a fixed [weight] or follows [weightBy], from 0 to 1.
  void lane(
    String name, {
    required LaneMode mode,
    double? order,
    double? weight,
    Signal? weightBy,
  });

  /// Fades the lane's weight to 0 over [ms], from [at] or now, then empties it.
  void release(String name, {required double ms, double? at});

  /// Starts [move] in [lane] (default main), at [at] or now, on the clock or on [time].
  ///
  /// On a [Value] or a smoothed value, the move's `t` is the number. On a [PausableTime], `t` is
  /// the ms that time has run since the run started, so the move holds while it is paused.
  ///
  /// On a fresh element not yet drawn whose target lane is still empty, a clock run with [at] in
  /// the past starts at [at], so its first frame shows it already part-way through; once drawn or
  /// once the lane holds runs or releases, a past [at] starts now.
  Run<P> run<P>(
    Move<P> move,
    P params, {
    String? lane,
    double? at,
    Signal? time,
  });

  /// Marks a cut and places [pose] immediately in [lane] (default main), overtaking earlier runs
  /// on those keys at now while leaving other keys in the lane alone.
  void set(Pose pose, {String? lane});

  /// Marks the element's next pose as a deliberate jump: the writer is told to cut before it, the
  /// checks split its frames there, and elements derived from it are cut too.
  void cut();

  /// Stops the runs in [lane], or in every lane when it is null, where they are: each lane keeps
  /// the pose it reached, as [Run.stop] does for one run.
  ///
  /// With [waiting], only those whose `at` is still to come, and what moves goes on. A run that
  /// waits starts at its time whatever was asked for since, so call those off before asking for
  /// something else: `card..stop(waiting: true)..springTo({'x': 40})`.
  void stop({String? lane, bool waiting = false});

  /// Takes the element out at [at] or now, with no exit. An element already leaving ignores it,
  /// unless [now] is true: then its exit is cut short and it goes at once.
  void remove({double? at, bool now = false});

  /// Plays [exit] from [at] or now, then takes the element out. Until then it takes no runs,
  /// unless [stay] calls the exit off.
  void removeWith<P>(Move<P> exit, P params, {double? at});

  /// Calls a [remove] or [removeWith] off, whether it has begun or still waits, and returns whether
  /// the element is still there: false once it was taken out.
  ///
  /// What the exit moved rests where it is, and a run started now sets off from there at the speed
  /// it had: `if (card.stay()) card.springTo({'x': 0, 'opacity': 1})`. What the exit left alone
  /// goes on as it was.
  bool stay();

  /// The runs the element holds at the clock's now, oldest first; reading it changes no pose.
  List<RunInfo> runs();

  /// Inspection snapshots of the element's lanes in stacking order at the clock's now.
  List<LaneInfo> lanes();

  /// Approximate velocity of each property in units per second at the clock's now.
  Pose speeds();

  /// Complete inspection snapshot of this element at the clock's now.
  ElementInspection<N> inspect();

  /// Read-only [Signal] of this element's composed pose for [key], for [Engine.watch] and
  /// [Engine.cross].
  ///
  /// Cannot be passed to [run] (`time:`), [lane] (`weightBy:`), or [Engine.smooth].
  Signal signal(String key);
}

/// Which way a signal went over a [Engine.cross] point.
enum Direction { forward, back }

/// Keeps every element's motion continuous, combined and timed, and writes the poses on the clock's
/// frames. [createEngine] makes one.
abstract interface class Engine<N> implements InspectableEngine {
  /// Makes an element for [node] that rests at [rest] until a run moves it. Hand each node to the
  /// engine once.
  Element<N> element(N node, Pose rest);

  /// Makes an element whose pose in each tick is [fn] of [inputs]' poses in that same tick.
  /// [fn] must return the same keys every time, as a move must.
  Element<N> derive(
    N node,
    List<Element<N>> inputs,
    Pose Function(List<Pose> poses) fn,
  );

  /// A number the app sets, starting at [initial], for moves, lane weights and run time to read.
  ///
  /// Optional [min] and [max] bound every set value: when [give] is omitted, values are hard-clamped;
  /// when [give] is provided (requires [min] or [max]), overshoot past either edge is softened with
  /// rubber-band resistance. Callers driving a rubber-banded [Value] from drag deltas must
  /// accumulate the raw unclamped offset separately rather than feeding `value.current + delta`.
  Value value(double initial, {double? min, double? max, double? give});

  /// A number that springs after [source] each time it is set, with [spring] or the given
  /// [stiffness] and [damping] (defaults 170 and 26).
  Signal smooth(
    Value source, {
    double? stiffness,
    double? damping,
    SpringOptions? spring,
  });

  /// Composes and writes every element at the clock's now, without waiting for a frame and without
  /// a [Call].
  void draw();

  /// Calls [fn] with the signal's value after the writes and before the flush of each tick it changed in, and on
  /// the first tick after `watch`. Returns a function that stops it.
  void Function() watch(Signal signal, void Function(double value) fn);

  /// As [watch], for what follows several [signals], such as a camera or a painter: calls [fn] with
  /// their values in order, once for each tick in which any of them changed.
  void Function() watchAny(
    Iterable<Signal> signals,
    void Function(List<double> values) fn,
  );

  /// Calls [listener] with [Direction.forward] when [signal] goes from below [at] to [at] or above, and
  /// [Direction.back] the other way; never at creation. Returns a function that stops it.
  void Function() cross(
    Signal signal,
    double at,
    void Function(Direction direction) listener,
  );

  /// The clock's time in ms as a signal; the same object on every call. Not a run's `time` or a lane's weight.
  Signal time();

  /// A time of its own, at 0 now and running unless [running] is false, that the app pauses,
  /// resumes and slows down: a run's `time` for motion that should stop where it is while nobody
  /// sees it and carry on from there, or play in slow motion. [rate] is the ms it passes for each
  /// ms of the clock. Not a lane's weight or a smooth source.
  PausableTime pausableTime({bool running = true, double rate = 1});

  /// Calls [fn] once after [ms] on this engine's clock; returns a function that cancels it.
  /// Pending callbacks do not run after [dispose].
  ///
  /// The first frame after that time calls it, but what it starts begins when it was due: [time]
  /// stands there meanwhile, so timers that start timers don't add up the waits for a frame. It is
  /// never before the last frame that was drawn nor before the last call made on the engine.
  void Function() after(double ms, void Function() fn);

  /// Schedules a named cue [name] at [at], when [run] lands, or on the next tick. A cue at a
  /// landing follows the run: [Run.change] moves it to the new landing.
  /// Returns a function that cancels the cue before it fires.
  void Function() cue(String name, {double? at, Run<Object?>? run});

  /// Calls [listener] whenever a cue fires on this engine. Returns a function that removes it.
  void Function() onCue(void Function(CueEvent event) listener);

  /// Shows every element where it was at [time] on this engine's clock, and holds it there: call it
  /// again with another time, earlier or later, to play the past back at any speed. [time] is kept
  /// within what the engine has, the `history` [createEngine] was given; gives the time shown.
  ///
  /// [Engine.time] reads that time meanwhile. [watch], [cross], [after] and [cue] wait. Nodes that
  /// came later are taken out, their place kept, and those gone since are back.
  ///
  /// ```dart
  /// // Each frame, while the rewind button is held:
  /// engine.rewindTo(engine.time().current - 2 * frameMs);
  /// // When it is let go:
  /// engine.resume();
  /// ```
  ///
  /// Throws a [StateError] on an engine made without a history.
  double rewindTo(double time);

  /// Whether the engine is held at a moment of its past by [rewindTo].
  bool get rewinding;

  /// Goes on from the moment [rewindTo] shows, as if nothing after it had happened: every run at
  /// the speed it had then, a timer or cue that has since gone off due again. What was made after
  /// it is let go. Does nothing when the engine is not rewinding.
  ///
  /// A call that changes the motion while the engine rewinds, such as a new run, resumes it first,
  /// so that run starts from the pose and speed of the moment shown. What the app itself keeps,
  /// such as a score, is the app's to put back.
  void resume();

  /// Calls [listener] with every call made on the engine, its elements, runs and values; returns a
  /// function that stops it. [record] uses it.
  void Function() onCall(void Function(Call<N> call) listener);

  @override
  List<ElementInspection<N>> inspectAll();

  @override
  ElementInspection<N>? inspectNode(Object? node);

  /// Stops the engine for good, then disposes its writer: it never draws or asks the clock for a
  /// frame again, so a tick already asked for does nothing. Runs, values and removals after it
  /// change nothing; making an element after it throws. Call it where the screen that shows the
  /// engine closes, in place of stopping the clock and then disposing the writer.
  void dispose();
}

/// A move with its params, handed to a caller that works for any params type.
typedef Bound = R Function<R>(R Function<P>(Move<P> move, P params) use);

/// A lane's weight as a call records it.
sealed class Weight {
  const Weight();
}

/// A lane weight given as a number from 0 to 1.
final class FixedWeight extends Weight {
  /// The weight.
  final double n;
  const FixedWeight(this.n);
}

/// A lane weight read from a [Value], by its id.
final class ValueWeight extends Weight {
  /// The id of the value.
  final int value;
  const ValueWeight(this.value);
}

/// One engine call, stamped with the clock time it was made at. Elements, runs and values are ids.
sealed class Call<N> {
  /// Clock ms the call was made at. A rewind doesn't take it back.
  final double time;
  const Call(this.time);
}

/// [Engine.element] made an element.
final class ElementCall<N> extends Call<N> {
  /// The new element's id.
  final int element;

  /// Its node.
  final N node;

  /// Its rest pose.
  final Pose rest;
  const ElementCall(super.time, this.element, this.node, this.rest);
}

/// [Element.lane] declared a lane.
final class LaneCall<N> extends Call<N> {
  /// The element's id.
  final int element;

  /// The lane's name.
  final String name;

  /// How the lane combines with what is below it.
  final LaneMode mode;

  /// Its order, or null for declaration order.
  final double? order;

  /// Its weight, or null for 1.
  final Weight? weight;
  const LaneCall(
    super.time,
    this.element,
    this.name,
    this.mode,
    this.order,
    this.weight,
  );
}

/// [Element.release] faded a lane out.
final class ReleaseCall<N> extends Call<N> {
  /// The element's id.
  final int element;

  /// The lane's name.
  final String name;

  /// How long the fade lasts, in ms.
  final double ms;

  /// Clock ms the fade starts at, or null for now.
  final double? at;
  const ReleaseCall(super.time, this.element, this.name, this.ms, this.at);
}

/// [Element.run] started a run.
final class RunCall<N> extends Call<N> {
  /// The element's id.
  final int element;

  /// The new run's id.
  final int run;

  /// The lane it runs in.
  final String lane;

  /// Clock ms it starts at, or null for now.
  final double? at;

  /// The id of the value that drives its time, or null for the clock.
  final int? value;

  /// The move and its params, for a replay to call again.
  final Bound bound;
  const RunCall(
    super.time,
    this.element,
    this.run,
    this.lane,
    this.at,
    this.value,
    this.bound,
  );
}

/// [Run.change] gave a run new params.
final class ChangeCall<N> extends Call<N> {
  /// The run's id.
  final int run;

  /// The new params.
  final Object? params;
  const ChangeCall(super.time, this.run, this.params);
}

/// [Run.stop] stopped a run.
final class StopCall<N> extends Call<N> {
  /// The run's id.
  final int run;
  const StopCall(super.time, this.run);
}

/// [Element.cut] marked a jump.
final class CutCall<N> extends Call<N> {
  /// The element's id.
  final int element;
  const CutCall(super.time, this.element);
}

/// [Element.remove] or [Element.removeWith] took an element out.
final class RemoveCall<N> extends Call<N> {
  /// The element's id.
  final int element;

  /// The exit move and its params, or null for none.
  final Bound? exit;

  /// Clock ms it goes, or null for now.
  final double? at;

  /// Whether it cut an exit already playing short.
  final bool now;
  const RemoveCall(
    super.time,
    this.element,
    this.exit,
    this.at, {
    this.now = false,
  });
}

/// [Element.stay] called an exit off.
final class StayCall<N> extends Call<N> {
  /// The element's id.
  final int element;
  const StayCall(super.time, this.element);
}

/// [Engine.value] made a value.
final class ValueCall<N> extends Call<N> {
  /// The new value's id.
  final int value;

  /// Its first number.
  final double initial;

  /// Optional lower bound on the value.
  final double? min;

  /// Optional upper bound on the value.
  final double? max;

  /// Optional rubber-band softness beyond [min] or [max]; null for a hard clamp.
  final double? give;

  /// Creates a recorded [Engine.value] call at [time].
  const ValueCall(
    super.time,
    this.value,
    this.initial, {
    this.min,
    this.max,
    this.give,
  });
}

/// [Value.flingTo] flung a value.
final class FlingCall<N> extends Call<N> {
  /// The value's id.
  final int value;

  /// Optional initial speed override in units per second, or null to inherit current speed.
  final double? speed;

  /// Per-millisecond deceleration rate in `(0, 1)`.
  final double rate;

  /// Candidate snap positions, if given.
  final List<double>? points;

  /// Custom snap rule evaluated on the projected landing position, if given.
  final double Function(double projected)? snap;

  /// Spring options used when snapping or returning to a bound, or null for the default spring.
  final SpringOptions? spring;

  /// Speed cutoff in units per second for free decay.
  final double restSpeed;

  /// Creates a recorded [Value.flingTo] call at [time].
  const FlingCall(
    super.time,
    this.value, {
    this.speed,
    required this.rate,
    this.points,
    this.snap,
    this.spring,
    required this.restSpeed,
  });
}

/// [Engine.smooth] made a smoothed value.
final class SmoothCall<N> extends Call<N> {
  /// The new value's id.
  final int value;

  /// The id of the value it follows.
  final int source;

  /// Its spring's stiffness.
  final double stiffness;

  /// Its spring's damping.
  final double damping;
  const SmoothCall(
    super.time,
    this.value,
    this.source,
    this.stiffness,
    this.damping,
  );
}

/// [Value.set] set a value.
final class SetCall<N> extends Call<N> {
  /// The value's id.
  final int value;

  /// The number set.
  final double n;

  /// Whether it jumped rather than letting followers spring.
  final bool jump;
  const SetCall(super.time, this.value, this.n, this.jump);
}

/// [Engine.pausableTime] made a pausable time.
final class PausableTimeCall<N> extends Call<N> {
  /// The new time's id, as runs on it name it.
  final int value;

  /// Whether it began running.
  final bool running;

  /// The ms it passes for each ms of the clock.
  final double rate;
  const PausableTimeCall(super.time, this.value, this.running, {this.rate = 1});
}

/// [PausableTime.setRate] slowed a time down or sped it up.
final class RateCall<N> extends Call<N> {
  /// The time's id.
  final int value;

  /// The rate it turns to.
  final double rate;

  /// How long it takes to turn to it, in clock ms.
  final double ms;

  /// Creates a recorded [PausableTime.setRate] call at [time].
  const RateCall(super.time, this.value, this.rate, this.ms);
}

/// [PausableTime.pause] or [PausableTime.resume] was called.
final class PauseCall<N> extends Call<N> {
  /// The time's id.
  final int value;

  /// Whether it was resumed rather than paused.
  final bool running;
  const PauseCall(super.time, this.value, this.running);
}

/// [Engine.rewindTo] showed a moment of the past.
final class RewindCall<N> extends Call<N> {
  /// The moment shown, on the engine's clock.
  final double to;

  /// Creates a recorded [Engine.rewindTo] call at [time].
  const RewindCall(super.time, this.to);
}

/// [Engine.resume] went on from the moment shown.
final class ResumeCall<N> extends Call<N> {
  /// Creates a recorded [Engine.resume] call at [time].
  const ResumeCall(super.time);
}

/// [Engine.policy] set the motion policy.
final class PolicyCall<N> extends Call<N> {
  /// The policy set.
  final MotionPolicy policy;

  /// Creates a recorded [Engine.policy] call at [time] with [policy].
  const PolicyCall(super.time, this.policy);
}

/// [Engine.cue] scheduled a cue.
final class CueCall<N> extends Call<N> {
  /// The cue's name.
  final String name;

  /// Clock ms the cue was scheduled for, or null if omitted.
  final double? at;

  /// The bound run's id, or null if unbound.
  final int? run;

  /// Creates a recorded [Engine.cue] call at [time].
  const CueCall(super.time, this.name, {this.at, this.run});
}

/// [Element] by a name that does not clash with Flutter's own `Element`.
typedef GerakElement<N> = Element<N>;
