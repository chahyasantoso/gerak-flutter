/// A number per property: x, y, rotate, scale, opacity or any custom name, as an offset from layout.
typedef Pose = Map<String, double>;

/// How a lane combines with what is below it.
enum LaneMode { replace, add }

/// When a run began (clock ms), the pose it began from, and the speed there in units per second.
final class Start {
  final double at;

  /// Every key the move returns; one nothing has written is its identity (1 for scales and opacity, else 0).
  final Pose pose;
  final Pose speed;

  /// The mode of the run's lane: an `add` lane's pose is an offset whose neutral is each key's identity.
  final LaneMode mode;

  const Start({
    required this.at,
    required this.pose,
    required this.speed,
    required this.mode,
  });
}

/// Anything with an engine id, such as an [Element].
abstract interface class Identified {
  int get id;
}

/// What a move may read beyond its own run: other elements, by the engine that runs it.
abstract interface class World {
  /// The pose [element] shows at clock time [time]. Throws for a time older than the engine keeps.
  Pose poseOf(Identified element, double time);
}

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

  /// The move's name as `runs()` lists it.
  final String name;

  const Move(this._fn, {this.name = 'anonymous'});

  Pose? call(double t, Start start, P params, World world) =>
      _fn(t, start, params, world);
}

abstract interface class Clock {
  double now();
  void schedule(void Function() tick);
}

/// How a pose reaches the screen. [cut], [flush] and [dispose] do nothing unless a writer needs them.
abstract class Writer<N> {
  void write(N node, Pose pose);

  /// The next write of [node] is a cut: a jump on purpose, not a step of the motion.
  void cut(N node) {}

  /// With [keep], the writer takes the node out but keeps its place, so a later [write] puts it back there.
  void detach(N node, {bool keep = false});

  void flush() {}

  /// Frees every kept place and forgets every node; a write after it throws.
  void dispose() {}
}

/// A number that changes over time, read at the clock's now.
abstract interface class Signal {
  double get current;

  /// Rate of change in units per second at now.
  double get speed;
}

/// A number the app sets.
abstract interface class Value implements Signal {
  void set(double n, {bool jump = false});
}

abstract interface class Run<P> {
  void change(P params);
  void stop();
}

/// Where a held run is: before its `at`, moving, past its move's `null`, or stopped.
enum RunStatus { waiting, running, ended, stopped }

/// A run as [Element.runs] lists it.
final class RunInfo {
  final String lane;

  /// The move's name, or "anonymous".
  final String move;

  /// The clock time the run starts at.
  final double at;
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

abstract interface class Element<N> implements Identified {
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
  Run<P> run<P>(
    Move<P> move,
    P params, {
    String? lane,
    double? at,
    Signal? time,
  });

  void cut();

  /// Takes the element out at [at] or now, with no exit.
  void remove({double? at});

  /// Plays [exit] from [at] or now, then takes the element out.
  void removeWith<P>(Move<P> exit, P params, {double? at});

  /// The runs the element holds at the clock's now, oldest first; reading it changes no pose.
  List<RunInfo> runs();
}

/// Which way a signal went over a [Engine.cross] point.
enum Direction { forward, back }

abstract interface class Engine<N> {
  Element<N> element(N node, Pose rest);

  /// Makes an element whose pose in each tick is [fn] of [inputs]' poses in that same tick.
  /// [fn] must return the same keys every time, as a move must.
  Element<N> derive(
    N node,
    List<Element<N>> inputs,
    Pose Function(List<Pose> poses) fn,
  );

  Value value(double initial);

  Signal smooth(Value source, {double? stiffness, double? damping});

  void draw();

  /// Calls [fn] with the signal's value after the writes and before the flush of each tick it changed in, and on
  /// the first tick after `watch`. Returns a function that stops it.
  void Function() watch(Signal signal, void Function(double value) fn);

  /// Calls [listener] with [Direction.forward] when [signal] goes from below [at] to [at] or above, and
  /// [Direction.back] the other way; never at creation. Returns a function that stops it.
  void Function() cross(
    Signal signal,
    double at,
    void Function(Direction direction) listener,
  );

  /// The clock's time in ms as a signal; the same object on every call. Not a run's `time` or a lane's weight.
  Signal time();

  void Function() onCall(void Function(Call<N> call) listener);
}

/// A move with its params, handed to a caller that works for any params type.
typedef Bound = R Function<R>(R Function<P>(Move<P> move, P params) use);

/// A lane's weight as a call records it.
sealed class Weight {
  const Weight();
}

final class FixedWeight extends Weight {
  final double n;
  const FixedWeight(this.n);
}

final class ValueWeight extends Weight {
  final int value;
  const ValueWeight(this.value);
}

/// One engine call, stamped with the clock time it was made at. Elements, runs and values are ids.
sealed class Call<N> {
  final double time;
  const Call(this.time);
}

final class ElementCall<N> extends Call<N> {
  final int element;
  final N node;
  final Pose rest;
  const ElementCall(super.time, this.element, this.node, this.rest);
}

final class LaneCall<N> extends Call<N> {
  final int element;
  final String name;
  final LaneMode mode;
  final double? order;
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

final class ReleaseCall<N> extends Call<N> {
  final int element;
  final String name;
  final double ms;
  final double? at;
  const ReleaseCall(super.time, this.element, this.name, this.ms, this.at);
}

final class RunCall<N> extends Call<N> {
  final int element;
  final int run;
  final String lane;
  final double? at;
  final int? value;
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

final class ChangeCall<N> extends Call<N> {
  final int run;
  final Object? params;
  const ChangeCall(super.time, this.run, this.params);
}

final class StopCall<N> extends Call<N> {
  final int run;
  const StopCall(super.time, this.run);
}

final class CutCall<N> extends Call<N> {
  final int element;
  const CutCall(super.time, this.element);
}

final class RemoveCall<N> extends Call<N> {
  final int element;
  final Bound? exit;
  final double? at;
  const RemoveCall(super.time, this.element, this.exit, this.at);
}

final class ValueCall<N> extends Call<N> {
  final int value;
  final double initial;
  const ValueCall(super.time, this.value, this.initial);
}

final class SmoothCall<N> extends Call<N> {
  final int value;
  final int source;
  final double stiffness;
  final double damping;
  const SmoothCall(
    super.time,
    this.value,
    this.source,
    this.stiffness,
    this.damping,
  );
}

final class SetCall<N> extends Call<N> {
  final int value;
  final double n;
  final bool jump;
  const SetCall(super.time, this.value, this.n, this.jump);
}

/// [Element] by a name that does not clash with Flutter's own `Element`.
typedef GerakElement<N> = Element<N>;
