import 'dart:convert';
import 'dart:math' as math;

import '../core/collecting_writer.dart';
import '../core/compose.dart';
import '../core/engine.dart';
import '../core/manual_clock.dart';
import '../core/types.dart';
import '../moves/decay.dart' show SnapToParams;
import '../moves/math/spring.dart' show SpringOptions;
import '../moves/springs.dart' show SpringToParams;
import '../moves/stepped.dart';
import '../moves/timed.dart' show EaseToParams;
import 'jumps.dart';
import 'turn.dart';

const double _frame60 = 1000 / 60;
const double _defaultSettle = 3000;
const double _nearTolerance = 1e-6;
const double _timeTolerance = 1e-6;

/// Below this opacity an element is hidden, so a jump while it is hidden is not seen.
const double _hiddenOpacity = 0.05;

const List<String> _positionKeys = ['x', 'y', 'z', 'depth'];
const List<String> _turnKeys = ['rotate', 'rotateX', 'rotateY'];
const List<String> _scaleKeys = ['scale', 'scaleX', 'scaleY', 'scaleZ'];
const List<String> _sizeKeys = ['width', 'height'];
const List<String> _radiusKeys = [
  'radius',
  'radiusTL',
  'radiusTR',
  'radiusBR',
  'radiusBL',
];

// ---------------------------------------------------------------------------------------------------
// The motion a check runs.

/// What a motion function receives: the engine and a factory for named nodes. It reads the time
/// with `engine.time().current`, never a wall clock, a frame count or a random number.
abstract interface class MotionScene<N> {
  /// The engine the motion builds its elements on.
  Engine<N> get engine;

  /// Whether the scene's engine reduces motion ([MotionPolicy.isReduced]).
  bool get calm;

  /// A node named [name]. The same name may be asked for more than once.
  N node(String name, [Map<String, Object?>? props]);
}

/// Named input functions returned by a motion function. The check calls them with the script's
/// `args`; a JSON number arrives as a [double].
typedef MotionInputs = Map<String, Function>;

/// A twin of [inputs] whose functions do nothing: the same keys, for a part the app switches off,
/// such as a character asleep, without writing each no-op by hand. Each takes up to eight
/// positional arguments of any type and returns null, so it stands in for an input typed
/// `void Function(double)`, `void Function(double, double)` and the like. Named arguments are not
/// taken.
MotionInputs idleInputs(MotionInputs inputs) => {
  for (final key in inputs.keys) key: _idle,
};

Null _idle([
  Object? a,
  Object? b,
  Object? c,
  Object? d,
  Object? e,
  Object? f,
  Object? g,
  Object? h,
]) => null;

/// A motion: builds elements on the scene's engine and returns its inputs. It is generic in the node
/// type, so the same function runs in the app with real nodes and in [checkMotion] with
/// [MotionToken]s. Keep its state inside the function: each pass calls it afresh.
typedef Motion = MotionInputs Function<N>(MotionScene<N> scene);

/// A [MotionScene] over [engine] whose nodes come from [node].
MotionScene<N> motionScene<N>(
  Engine<N> engine,
  N Function(String name, Map<String, Object?>? props) node,
) => _Scene<N>(engine, node);

final class _Scene<N> implements MotionScene<N> {
  @override
  final Engine<N> engine;
  final N Function(String name, Map<String, Object?>? props) _node;
  const _Scene(this.engine, this._node);

  @override
  bool get calm => engine.policy.isReduced;

  @override
  N node(String name, [Map<String, Object?>? props]) => _node(name, props);
}

/// The node [checkMotion] hands a motion: a name, numbered `name#2` and on when a name repeats.
final class MotionToken {
  /// The node's name, with `#n` when the name repeats.
  final String name;

  /// The props the motion asked for the node with, if any.
  final Map<String, Object?>? props;
  const MotionToken(this.name, [this.props]);

  @override
  String toString() => name;
}

// ---------------------------------------------------------------------------------------------------
// The script.

/// One script step, [after] ms after the step before.
sealed class MotionStep {
  /// Ms after the step before.
  final double after;
  const MotionStep(this.after);
}

/// An input called once.
final class CallStep extends MotionStep {
  /// The name of the input to call.
  final String call;

  /// The arguments it gets.
  final List<Object?> args;
  const CallStep(this.call, {this.args = const [], double after = 0})
    : super(after);
}

/// An input called every 1/60 s over [ms], with a first argument going from [from] to [to].
final class SweepStep extends MotionStep {
  /// The name of the input to call.
  final String sweep;

  /// The first argument at the start of the sweep.
  final double from;

  /// The first argument at its end.
  final double to;

  /// How long the sweep lasts.
  final double ms;

  /// The arguments after the first.
  final List<Object?> args;
  const SweepStep(
    this.sweep, {
    required this.from,
    required this.to,
    required this.ms,
    this.args = const [],
    double after = 0,
  }) : super(after);
}

/// Every pose and every element's runs, kept under [probe].
final class ProbeStep extends MotionStep {
  /// The name the probe is kept under in [MotionReport.probes].
  final String probe;
  const ProbeStep(this.probe, {double after = 0}) : super(after);
}

/// What one element may do: the largest step of a key group (`position`, `turn`, `scale`, `size`,
/// `radius`, or any other key alone) before it can be a jump, and the keys that step on purpose.
final class ElementLimits {
  /// The largest step per key group before it counts as a jump.
  final Map<String, double> groups;

  /// Keys that step on purpose, so their steps are never jumps.
  final List<String> steps;
  const ElementLimits({this.groups = const {}, this.steps = const []});
}

/// The inputs [checkMotion] plays: bursts of steps, how long to wait for rest, and limits per
/// element. [parseMotionScript] reads one from JSON.
final class MotionScript {
  /// Bursts of steps; each burst is played in full, then the motion is let settle.
  final List<List<MotionStep>> bursts;

  /// The longest wait, in ms, for the motion to come to rest after a burst or a step of the slow pass.
  final double settle;

  /// Limits by element name, without its `#n`.
  final Map<String, ElementLimits>? limits;

  const MotionScript({
    required this.bursts,
    this.settle = _defaultSettle,
    this.limits,
  });
}

bool _isNonNegativeFinite(Object? value) =>
    value is num && value.isFinite && value >= 0;

bool _isFinite(Object? value) => value is num && value.isFinite;

/// JSON numbers are all doubles in the script, so `3` reaches an input that takes a [double].
Object? _jsonArg(Object? value) => switch (value) {
  final int n => n.toDouble(),
  final List<Object?> list => [for (final item in list) _jsonArg(item)],
  final Map<String, Object?> map => {
    for (final MapEntry(:key, :value) in map.entries) key: _jsonArg(value),
  },
  _ => value,
};

List<Object?> _argsOf(Map<String, Object?> raw, String where) {
  final args = raw['args'] ?? const <Object?>[];
  if (args is! List) throw FormatException('$where.args must be an array');
  return [for (final arg in args) _jsonArg(arg)];
}

MotionStep _parseStep(Object? raw, int burstIndex, int stepIndex) {
  final where = 'bursts[$burstIndex][$stepIndex]';
  if (raw is! Map<String, Object?>) {
    throw FormatException('$where must be an object');
  }
  final hasCall = raw.containsKey('call');
  final hasSweep = raw.containsKey('sweep');
  final hasProbe = raw.containsKey('probe');
  final kinds = [hasCall, hasSweep, hasProbe].where((has) => has).length;
  if (kinds != 1) {
    throw FormatException(
      '$where must have exactly one of "call", "sweep", or "probe"',
    );
  }
  final after = raw['after'] ?? 0;
  if (!_isNonNegativeFinite(after)) {
    throw FormatException('$where.after must be a non-negative finite number');
  }
  final afterMs = (after as num).toDouble();

  if (hasCall) {
    final call = raw['call'];
    if (call is! String || call.isEmpty) {
      throw FormatException('$where.call must be a non-empty string');
    }
    return CallStep(call, args: _argsOf(raw, where), after: afterMs);
  }
  if (hasSweep) {
    final sweep = raw['sweep'];
    if (sweep is! String || sweep.isEmpty) {
      throw FormatException('$where.sweep must be a non-empty string');
    }
    final from = raw['from'];
    final to = raw['to'];
    final ms = raw['ms'];
    if (!_isFinite(from)) {
      throw FormatException('$where.from must be a finite number');
    }
    if (!_isFinite(to)) {
      throw FormatException('$where.to must be a finite number');
    }
    if (!_isNonNegativeFinite(ms)) {
      throw FormatException('$where.ms must be a non-negative finite number');
    }
    return SweepStep(
      sweep,
      from: (from as num).toDouble(),
      to: (to as num).toDouble(),
      ms: (ms as num).toDouble(),
      args: _argsOf(raw, where),
      after: afterMs,
    );
  }
  final probe = raw['probe'];
  if (probe is! String || probe.isEmpty) {
    throw FormatException('$where.probe must be a non-empty string');
  }
  return ProbeStep(probe, after: afterMs);
}

Map<String, ElementLimits> _parseLimits(Object? raw) {
  if (raw is! Map<String, Object?>) {
    throw const FormatException('limits must be an object');
  }
  final out = <String, ElementLimits>{};
  for (final MapEntry(key: name, value: entry) in raw.entries) {
    if (entry is! Map<String, Object?>) {
      throw FormatException('limits.$name must be an object');
    }
    final groups = <String, double>{};
    var steps = const <String>[];
    for (final MapEntry(:key, :value) in entry.entries) {
      if (key == 'steps') {
        if (value is! List || value.any((item) => item is! String)) {
          throw FormatException(
            'limits.$name.steps must be an array of strings',
          );
        }
        steps = [for (final item in value) item as String];
      } else {
        if (!_isNonNegativeFinite(value)) {
          throw FormatException(
            'limits.$name.$key must be a non-negative finite number',
          );
        }
        groups[key] = (value as num).toDouble();
      }
    }
    out[name] = ElementLimits(groups: groups, steps: steps);
  }
  return out;
}

/// Parses and validates a JSON motion script, throwing a [FormatException] on invalid input.
MotionScript parseMotionScript(String text) {
  Object? raw;
  try {
    raw = jsonDecode(text);
  } on FormatException catch (error) {
    throw FormatException('Invalid motion script JSON: ${error.message}');
  }
  if (raw is! Map<String, Object?>) {
    throw const FormatException('Motion script must be a JSON object');
  }
  final rawBursts = raw['bursts'];
  if (rawBursts is! List) {
    throw const FormatException('Motion script must have a bursts array');
  }
  final bursts = <List<MotionStep>>[];
  for (var b = 0; b < rawBursts.length; b += 1) {
    final burst = rawBursts[b];
    if (burst is! List) throw FormatException('bursts[$b] must be an array');
    bursts.add([
      for (var s = 0; s < burst.length; s += 1) _parseStep(burst[s], b, s),
    ]);
  }
  final settle = raw['settle'] ?? _defaultSettle;
  if (!_isNonNegativeFinite(settle)) {
    throw const FormatException('settle must be a non-negative finite number');
  }
  final rawLimits = raw['limits'];
  return MotionScript(
    bursts: bursts,
    settle: (settle as num).toDouble(),
    limits: rawLimits == null ? null : _parseLimits(rawLimits),
  );
}

// ---------------------------------------------------------------------------------------------------
// The report.

/// What [checkMotion] found: jumps, elements that settle somewhere else when inputs overlap, frame-
/// rate differences, errors and probes.
final class MotionReport {
  /// True when there are no errors, jumps, settled-off elements or half-rate differences.
  final bool clean;

  /// An element that moves much further in one frame than in the frames around it.
  final List<String> jumps;

  /// An element that comes to rest somewhere else when inputs overlap than when each settles first.
  final List<String> settledOff;

  /// An element whose pose at 30 fps differs from its pose at 60 fps at the same time.
  final List<String> frameRate;

  /// Errors thrown while the motion ran.
  final List<String> errors;

  /// Elements still moving when a wait reached `settle`: reported, but not a fault.
  final List<String> stillMoving;

  /// At each probe, each element's pose, from the overlapping pass.
  final Map<String, Map<String, Pose>> probes;

  /// At each probe, each element's held runs, keyed like [probes].
  final Map<String, Map<String, List<RunInfo>>> runs;

  const MotionReport({
    required this.clean,
    required this.jumps,
    required this.settledOff,
    required this.frameRate,
    required this.errors,
    required this.stillMoving,
    required this.probes,
    required this.runs,
  });

  /// The report as plain JSON values, the shape `dart run gerak:check` prints.
  Map<String, Object?> toJson() => {
    'clean': clean,
    'errors': errors,
    'jumps': jumps,
    'settledOff': settledOff,
    'frameRate': frameRate,
    'stillMoving': stillMoving,
    'probes': probes,
    'runs': {
      for (final MapEntry(key: probe, value: byElement) in runs.entries)
        probe: {
          for (final MapEntry(key: name, value: held) in byElement.entries)
            name: [
              for (final run in held)
                {
                  'lane': run.lane,
                  'move': run.move,
                  'at': run.at,
                  'state': run.state.name,
                },
            ],
        },
    },
  };

  @override
  String toString() {
    final lines = <String>[clean ? 'clean' : 'not clean'];
    void section(String title, List<String> items) {
      if (items.isEmpty) return;
      lines.add('$title:');
      lines.addAll(items.map((item) => '  $item'));
    }

    section('errors', errors);
    section('jumps', jumps);
    section('settled off', settledOff);
    section('frame rate', frameRate);
    section('still moving', stillMoving);
    return lines.join('\n');
  }
}

// ---------------------------------------------------------------------------------------------------
// One pass.

final class _FrameSnapshot {
  final int index;
  final double time;
  final Map<String, Pose> poses;
  const _FrameSnapshot(this.index, this.time, this.poses);
}

/// An input call made by a pass, at its clock time.
final class _Action {
  final double time;
  final String input;
  final List<Object?> args;
  const _Action(this.time, this.input, this.args);
}

/// How a pass decides its calls: from the script, waiting for rest when slow, or the calls another
/// pass made.
sealed class _PassPlan {
  const _PassPlan();
}

final class _ScriptPlan extends _PassPlan {
  final List<List<MotionStep>> bursts;
  final bool slow;
  final double settle;
  const _ScriptPlan(this.bursts, {required this.slow, required this.settle});
}

final class _CallsPlan extends _PassPlan {
  final List<_Action> actions;
  final List<double> burstEndTimes;
  const _CallsPlan(this.actions, this.burstEndTimes);
}

final class _BurstEnd {
  final Map<String, Pose> poses;

  /// Elements written in the burst's last frame: still moving, so not compared.
  final Set<String> moving;
  const _BurstEnd(this.poses, this.moving);
}

final class _PassResult {
  final List<_FrameSnapshot> frames = [];
  final List<_BurstEnd> burstEnds = [];
  final List<double> burstEndTimes = [];
  final List<_Action> actions = [];
  final Set<String> seenBaseNames = {};
  final List<String> errors = [];
  List<String> stillMoving = const [];
  final Map<String, Map<String, Pose>> probes = {};
  final Map<String, Map<String, List<RunInfo>>> runs = {};
  final Map<String, Map<String, Set<double>>> steppedKeys = {};
  final Map<String, Map<String, double>> wrappedKeys = {};
  final Map<String, List<String>> derivedFrom = {};
  final Map<String, List<double>> cuts = {};
}

final class _StubWorld implements World {
  const _StubWorld();
  @override
  Pose poseOf(Identified element, double time) => {};
}

/// The engine handed to the motion: the real one, keeping each element it makes by name.
final class _KeepingEngine<N> implements Engine<N> {
  final Engine<N> _engine;
  final void Function(N node, Element<N> made) _keep;
  _KeepingEngine(this._engine, this._keep);

  @override
  MotionPolicy get policy => _engine.policy;

  @override
  set policy(MotionPolicy value) {
    _engine.policy = value;
  }

  @override
  Element<N> element(N node, Pose rest) {
    final made = _engine.element(node, rest);
    _keep(node, made);
    return made;
  }

  @override
  Element<N> derive(
    N node,
    List<Element<N>> inputs,
    Pose Function(List<Pose> poses) fn,
  ) {
    final made = _engine.derive(node, inputs, fn);
    _keep(node, made);
    return made;
  }

  @override
  Value value(double initial, {double? min, double? max, double? give}) =>
      _engine.value(initial, min: min, max: max, give: give);

  @override
  Signal smooth(
    Value source, {
    double? stiffness,
    double? damping,
    SpringOptions? spring,
  }) => _engine.smooth(
    source,
    stiffness: stiffness,
    damping: damping,
    spring: spring,
  );

  @override
  void draw() => _engine.draw();

  @override
  void Function() watch(Signal signal, void Function(double value) fn) =>
      _engine.watch(signal, fn);

  @override
  void Function() watchAny(
    Iterable<Signal> signals,
    void Function(List<double> values) fn,
  ) => _engine.watchAny(signals, fn);

  @override
  void Function() cross(
    Signal signal,
    double at,
    void Function(Direction direction) listener,
  ) => _engine.cross(signal, at, listener);

  @override
  Signal time() => _engine.time();

  @override
  PausableTime pausableTime({bool running = true, double rate = 1}) =>
      _engine.pausableTime(running: running, rate: rate);

  @override
  double rewindTo(double time) => _engine.rewindTo(time);

  @override
  bool get rewinding => _engine.rewinding;

  @override
  void resume() => _engine.resume();

  @override
  void Function() after(double ms, void Function() fn) => _engine.after(ms, fn);

  @override
  void Function() cue(String name, {double? at, Run<Object?>? run}) =>
      _engine.cue(name, at: at, run: run);

  @override
  void Function() onCue(void Function(CueEvent event) listener) =>
      _engine.onCue(listener);

  @override
  EngineStats stats() => _engine.stats();

  @override
  List<ElementInspection<N>> inspectAll() => _engine.inspectAll();

  @override
  ElementInspection<N>? inspectNode(Object? node) => _engine.inspectNode(node);

  @override
  bool get debugFrozen => _engine.debugFrozen;

  @override
  set debugFrozen(bool value) {
    _engine.debugFrozen = value;
  }

  @override
  void Function() onCall(void Function(Call<N> call) listener) =>
      _engine.onCall(listener);

  @override
  void dispose() => _engine.dispose();

  @override
  bool get disposed => _engine.disposed;
}

String _messageOf(Object error) => switch (error) {
  ArgumentError(:final message) when message != null => '$message',
  StateError(:final message) => message,
  UnsupportedError(:final message) when message != null => message,
  FormatException(:final message) => message,
  _ => error.toString().replaceFirst(RegExp(r'^(Exception|Error): '), ''),
};

String _baseNameOf(String name) => name.replaceFirst(RegExp(r'#\d+$'), '');

/// [n] at two decimals at most, with no trailing zeros: `2.5`, `3`, `0.33`.
String formatNumber(double n) {
  final rounded = double.parse(n.toStringAsFixed(2));
  return rounded == rounded.truncateToDouble()
      ? rounded.toInt().toString()
      : rounded.toString();
}

bool _near(double a, double b) =>
    (a - b).abs() <= math.max(_nearTolerance, _nearTolerance * b.abs());

double _frameTime(int index, double fps) => (index * 1000) / fps;

_PassResult _runPass(
  Motion motion,
  _PassPlan plan, {
  required double fps,
  required bool recordProbes,
  required MotionPolicy policy,
}) {
  final pass = _PassResult();
  final clock = ManualClock(0);
  final writer = CollectingWriter<MotionToken>(clock);
  final engine = createEngine<MotionToken>(
    clock: clock,
    writer: writer,
    policy: policy,
  );
  final elementNamesById = <int, String>{};
  final runElementNames = <int, String>{};

  void recordWrap(String name, Object? params) {
    final Map<String, double>? periods = switch (params) {
      SpringToParams(:final wrap) => wrap,
      EaseToParams(:final wrap) => wrap,
      SnapToParams(:final key, :final wrap) when wrap != null => {key: wrap},
      _ => null,
    };
    if (periods == null || periods.isEmpty) return;
    final byKey = pass.wrappedKeys[name] ??= {};
    for (final MapEntry(:key, :value) in periods.entries) {
      if (value.isFinite && value > 0) byKey[key] = value;
    }
  }

  engine.onCall((call) {
    switch (call) {
      case ElementCall<MotionToken>(:final element, :final node):
        elementNamesById[element] = node.name;
      case RunCall<MotionToken>(
        :final element,
        :final run,
        :final bound,
        :final at,
        :final time,
      ):
        final name = elementNamesById[element];
        if (name == null) return;
        runElementNames[run] = name;
        void inspect<P>(Move<P> move, P params) {
          recordWrap(name, params);
          final inputIds = derivedInputs(params);
          if (inputIds != null) {
            pass.derivedFrom[name] = [
              for (final id in inputIds) ?elementNamesById[id],
            ];
          }
          final moveFps = gridOf(move);
          if (moveFps == null) return;
          try {
            final start = Start(
              at: at ?? time,
              pose: const {},
              speed: const {},
              mode: LaneMode.replace,
              calm: engine.policy.isReduced,
            );
            final pose = move(0, start, params, const _StubWorld());
            if (pose == null) return;
            final byKey = pass.steppedKeys[name] ??= {};
            for (final key in pose.keys) {
              (byKey[key] ??= {}).add(moveFps);
            }
          } catch (_) {
            // A move that throws at t = 0 gets no stepped allowance.
          }
        }

        bound<void>(inspect);
      case ChangeCall<MotionToken>(:final run, :final params):
        final name = runElementNames[run];
        if (name != null) recordWrap(name, params);
      case LaneCall<MotionToken>():
      case ReleaseCall<MotionToken>():
      case StopCall<MotionToken>():
      case CutCall<MotionToken>():
      case RemoveCall<MotionToken>():
      case StayCall<MotionToken>():
      case ValueCall<MotionToken>():
      case SmoothCall<MotionToken>():
      case SetCall<MotionToken>():
      case FlingCall<MotionToken>():
      case PausableTimeCall<MotionToken>():
      case PauseCall<MotionToken>():
      case RateCall<MotionToken>():
      case RewindCall<MotionToken>():
      case ResumeCall<MotionToken>():
      case PolicyCall<MotionToken>():
      case CueCall<MotionToken>():
        break;
    }
  });

  final counts = <String, int>{};
  final handles = <String, Element<MotionToken>>{};
  final scene = motionScene<MotionToken>(
    _KeepingEngine(engine, (node, made) => handles[node.name] = made),
    (name, props) {
      pass.seenBaseNames.add(name);
      final count = (counts[name] ?? 0) + 1;
      counts[name] = count;
      return MotionToken(count == 1 ? name : '$name#$count', props);
    },
  );

  final MotionInputs inputs;
  try {
    inputs = motion<MotionToken>(scene);
  } catch (error) {
    pass.errors.add('motion: ${_messageOf(error)}');
    return pass;
  }

  final live = <MotionToken, Pose>{};
  var writeCursor = 0;
  var detachCursor = 0;
  var lastFrameWritten = <String>{};

  Set<String> syncLive() {
    final writtenNow = <String>{};
    while (writeCursor < writer.writes.length) {
      final entry = writer.writes[writeCursor];
      writeCursor += 1;
      live[entry.node] = Pose.of(entry.pose);
      writtenNow.add(entry.node.name);
    }
    while (detachCursor < writer.detached.length) {
      final entry = writer.detached[detachCursor];
      detachCursor += 1;
      live.remove(entry.node);
    }
    return writtenNow;
  }

  Map<String, Pose> posesNow() {
    syncLive();
    return {
      for (final MapEntry(:key, :value) in live.entries)
        key.name: Pose.of(value),
    };
  }

  var nextFrame = 0;
  void drawNextFrame() {
    final t = _frameTime(nextFrame, fps);
    clock.to(t);
    lastFrameWritten = syncLive();
    pass.frames.add(
      _FrameSnapshot(nextFrame, t, {
        for (final MapEntry(:key, :value) in live.entries)
          key.name: Pose.of(value),
      }),
    );
    nextFrame += 1;
  }

  // Draws every frame up to [time], then moves the clock there: a call within rounding of a frame
  // time comes after that frame, at every frame rate.
  void advanceTo(double time) {
    while (_frameTime(nextFrame, fps) <= time + _timeTolerance) {
      drawNextFrame();
    }
    if (time > clock.now()) clock.set(time);
  }

  // The elements the last frame wrote, when the engine still has motion to draw.
  List<String> stillMovingNow() =>
      clock.pending() ? [...lastFrameWritten] : const [];

  void waitUntilRest(double maxMs) {
    final deadline = clock.now() + maxMs;
    while (clock.pending() && _frameTime(nextFrame, fps) <= deadline) {
      drawNextFrame();
    }
  }

  void invokeInput(String name, List<Object?> args) {
    pass.actions.add(_Action(clock.now(), name, args));
    final fn = inputs[name];
    if (fn == null) {
      pass.errors.add('input "$name" is not returned by the motion');
      return;
    }
    try {
      Function.apply(fn, args);
    } catch (error) {
      pass.errors.add('input "$name": ${_messageOf(error)}');
    }
  }

  void endBurst() {
    pass.burstEnds.add(_BurstEnd(posesNow(), {...stillMovingNow()}));
    pass.burstEndTimes.add(clock.now());
  }

  switch (plan) {
    case _ScriptPlan(:final bursts, :final slow, :final settle):
      var currentTime = 0.0;
      for (final burst in bursts) {
        for (var stepIndex = 0; stepIndex < burst.length; stepIndex += 1) {
          final step = burst[stepIndex];
          if (slow && stepIndex > 0) {
            waitUntilRest(settle);
            currentTime = clock.now();
          } else {
            currentTime += step.after;
          }
          switch (step) {
            case CallStep(:final call, :final args):
              advanceTo(currentTime);
              invokeInput(call, args);
            case SweepStep(
              :final sweep,
              :final from,
              :final to,
              :final ms,
              :final args,
            ):
              final count = math.max(1, (ms / _frame60).round());
              for (var i = 1; i <= count; i += 1) {
                advanceTo(currentTime + (ms * i) / count);
                invokeInput(sweep, [from + ((to - from) * i) / count, ...args]);
              }
              currentTime += ms;
            case ProbeStep(:final probe):
              advanceTo(currentTime);
              if (recordProbes) {
                final poses = posesNow();
                pass.probes[probe] = poses;
                pass.runs[probe] = {
                  for (final name in poses.keys)
                    name: handles[name]?.runs() ?? const [],
                };
              }
          }
        }
        waitUntilRest(settle);
        currentTime = clock.now();
        endBurst();
      }
    case _CallsPlan(:final actions, :final burstEndTimes):
      var next = 0;
      for (final endTime in burstEndTimes) {
        for (; next < actions.length; next += 1) {
          final action = actions[next];
          if (action.time > endTime) break;
          advanceTo(action.time);
          invokeInput(action.input, action.args);
        }
        advanceTo(endTime);
        endBurst();
      }
  }

  for (final cut in writer.cuts) {
    (pass.cuts[cut.node.name] ??= []).add(cut.time);
  }
  pass.stillMoving = stillMovingNow();
  return pass;
}

// ---------------------------------------------------------------------------------------------------
// Key groups and jumps.

double _keyValue(Pose pose, String key) => pose[key] ?? identity(key);

/// A key group: position, turn, scale, size and radius keys measured together, every other key
/// alone.
String _groupOf(String name) {
  if (name == 'position' || _positionKeys.contains(name)) return 'position';
  if (name == 'turn' || _turnKeys.contains(name)) return 'turn';
  if (name == 'scale' || _scaleKeys.contains(name)) return 'scale';
  if (name == 'size' || _sizeKeys.contains(name)) return 'size';
  if (name == 'radius' || _radiusKeys.contains(name)) return 'radius';
  return name;
}

List<String>? _groupKeys(String group) => switch (group) {
  'position' => _positionKeys,
  'scale' => _scaleKeys,
  'size' => _sizeKeys,
  'radius' => _radiusKeys,
  _ => null,
};

double _distanceOver(
  Iterable<String> keys,
  Pose a,
  Pose b,
  Set<String> stepKeys,
) {
  var sum = 0.0;
  for (final key in keys) {
    if (stepKeys.contains(key)) continue;
    final d = _keyValue(b, key) - _keyValue(a, key);
    sum += d * d;
  }
  return math.sqrt(sum);
}

double _turnOver(Iterable<String> keys, Pose a, Pose b) {
  final pa = <String, double>{};
  final pb = <String, double>{};
  for (final key in keys) {
    pa[key] = _keyValue(a, key);
    pb[key] = _keyValue(b, key);
  }
  return turnBetween(pa, pb);
}

double _groupDistance(String group, Pose a, Pose b, Set<String> stepKeys) {
  if (group == 'turn') {
    return _turnOver(_turnKeys.where((k) => !stepKeys.contains(k)), a, b);
  }
  return _distanceOver(_groupKeys(group) ?? [group], a, b, stepKeys);
}

double _steppedGroupDistance(String group, Set<String> keys, Pose a, Pose b) {
  if (group == 'turn') {
    return _turnOver(_turnKeys.where(keys.contains), a, b);
  }
  final groupKeys = _groupKeys(group);
  return _distanceOver(
    groupKeys == null ? [group] : groupKeys.where(keys.contains),
    a,
    b,
    const {},
  );
}

/// The key groups the poses hold, leaving out [stepKeys].
List<String> groupsInPoses(List<Pose> poses, Set<String> stepKeys) {
  final groups = <String>{};
  for (final pose in poses) {
    for (final key in pose.keys) {
      if (!stepKeys.contains(key)) groups.add(_groupOf(key));
    }
  }
  return [...groups];
}

/// The step below which no default allowance calls a step a jump: 0.01 for opacity, else 0.005, so
/// a reported size never reads 0 at the report's two decimals.
double _jumpFloor(String group) => group == 'opacity' ? 0.01 : 0.005;

/// Builds the unbroken jump steps for one element and one key group across consecutive poses.
List<JumpStep> buildMotionJumpSteps(
  List<Pose> poses,
  String groupName, {
  double? limit,
  Set<String> stepKeys = const {},
  double Function(Pose a, Pose b)? distance,
}) {
  if (poses.length < 2) return const [];
  final first = poses.first;
  final group = _groupOf(groupName);
  final measure =
      distance ?? ((Pose a, Pose b) => _groupDistance(group, a, b, stepKeys));
  var allowed = limit;
  if (allowed == null) {
    var span = 0.0;
    for (var i = 1; i < poses.length; i += 1) {
      span = math.max(span, measure(first, poses[i]));
    }
    allowed = math.max(0.05 * span, _jumpFloor(group));
  }
  final steps = <JumpStep>[];
  for (var i = 1; i < poses.length; i += 1) {
    final prev = poses[i - 1];
    final next = poses[i];
    final hidden =
        groupName != 'opacity' &&
        (_keyValue(prev, 'opacity') < _hiddenOpacity ||
            _keyValue(next, 'opacity') < _hiddenOpacity);
    final size = hidden ? 0.0 : measure(prev, next);
    steps.add(JumpStep(size: size, frameLength: 1, allowed: allowed));
  }
  return steps;
}

String _fpsLabel(double fps) => formatNumber(fps);

/// The frame times where an element steps exempt: a grid step of its stepped runs or a `steps` key
/// change.
Set<double> _ownExemptFrames(
  _PassResult pass,
  String name,
  Map<String, ElementLimits>? limits,
) {
  final grids = <double>{
    for (final fpsSet in pass.steppedKeys[name]?.values ?? <Set<double>>[])
      ...fpsSet,
  };
  final stepKeys = limits?[_baseNameOf(name)]?.steps ?? const [];
  final times = <double>{};
  for (var i = 1; i < pass.frames.length; i += 1) {
    final prev = pass.frames[i - 1];
    final cur = pass.frames[i];
    final a = prev.poses[name];
    final b = cur.poses[name];
    final gridStep = grids.any(
      (fps) => gridIndex(cur.time, fps) != gridIndex(prev.time, fps),
    );
    final keyStep =
        a != null &&
        b != null &&
        stepKeys.any((k) => _keyValue(a, k) != _keyValue(b, k));
    if (gridStep || keyStep) times.add(cur.time);
  }
  return times;
}

/// For each derived element, the frame times where one of its inputs, transitively, steps exempt.
Map<String, Set<double>> _splitsOfDerived(
  _PassResult pass,
  Map<String, ElementLimits>? limits,
) {
  final inherited = <String, Set<double>>{};
  final exempt = <String, Set<double>>{};
  late Set<double> Function(String name, Set<String> seen) inheritedOf;
  Set<double> exemptOf(String name, Set<String> seen) {
    final known = exempt[name];
    if (known != null) return known;
    final times = _ownExemptFrames(pass, name, limits);
    times.addAll(inheritedOf(name, seen));
    exempt[name] = times;
    return times;
  }

  inheritedOf = (name, seen) {
    final known = inherited[name];
    if (known != null) return known;
    final times = <double>{};
    final next = {...seen, name};
    for (final input in pass.derivedFrom[name] ?? const <String>[]) {
      if (next.contains(input)) continue;
      times.addAll(exemptOf(input, next));
    }
    inherited[name] = times;
    return times;
  };
  for (final name in pass.derivedFrom.keys) {
    inheritedOf(name, const {});
  }
  return inherited;
}

final class _Run {
  final List<Pose> poses = [];
  final List<double> times = [];
}

final class _Tally {
  int count = 0;
  double largest = 0;
  double firstTime = 0;

  void addAll(List<JumpStep> steps, List<double> times) {
    for (final k in jumpsIn(steps)) {
      if (count == 0) firstTime = times[k];
      count += 1;
      if (steps[k].size > largest) largest = steps[k].size;
    }
  }

  String line(String name, String group, String passName, [String grid = '']) =>
      '$name $group jumps $count ${count == 1 ? 'time' : 'times'}, the largest '
      '${formatNumber(largest)}, the first at ${firstTime.round()} ms, $passName pass$grid';
}

List<String> _collectJumps(
  _PassResult pass,
  String passName,
  Map<String, ElementLimits>? limits,
) {
  final elementNames = <String>{
    for (final frame in pass.frames) ...frame.poses.keys,
  };
  final findings = <String>[];
  final derivedSplits = _splitsOfDerived(pass, limits);

  for (final name in elementNames) {
    final elementLimits = limits?[_baseNameOf(name)];
    final declaredSteps = <String>{...?elementLimits?.steps};

    // Unbroken runs of frames where this element exists, split at its cuts.
    final elementCuts = pass.cuts[name] ?? const <double>[];
    final dropped = derivedSplits[name] ?? const <double>{};
    final runs = <_Run>[];
    _Run? current;
    for (final frame in pass.frames) {
      final pose = frame.poses[name];
      if (pose == null) {
        current = null;
        continue;
      }
      final lastTime = current?.times.last;
      final cutBetween =
          lastTime != null &&
          elementCuts.any((c) => c > lastTime && c <= frame.time);
      if (current == null || cutBetween) {
        current = _Run();
        runs.add(current);
      }
      current.poses.add(pose);
      current.times.add(frame.time);
    }

    final allPoses = [for (final run in runs) ...run.poses];
    final steppedByKey = <String, Set<double>>{
      for (final MapEntry(:key, :value)
          in (pass.steppedKeys[name] ?? const <String, Set<double>>{}).entries)
        key: {...value},
    };
    final stepKeys = {...declaredSteps, ...steppedByKey.keys};

    for (final group in groupsInPoses(allPoses, stepKeys)) {
      final limit = elementLimits?.groups[group];
      final tally = _Tally();
      for (final run in runs) {
        final steps = buildMotionJumpSteps(
          run.poses,
          group,
          limit: limit,
          stepKeys: stepKeys,
        );
        final keptSteps = <JumpStep>[];
        final keptTimes = <double>[];
        for (var i = 0; i < steps.length; i += 1) {
          final time = run.times[i + 1];
          if (dropped.contains(time)) continue;
          keptSteps.add(steps[i]);
          keptTimes.add(time);
        }
        tally.addAll(keptSteps, keptTimes);
      }
      if (tally.count > 0) findings.add(tally.line(name, group, passName));
    }

    if (steppedByKey.isEmpty) continue;
    final steppedGroups =
        <String, ({String group, List<double> fpsList, Set<String> keys})>{};
    for (final MapEntry(:key, value: fpsSet) in steppedByKey.entries) {
      if (declaredSteps.contains(key) || fpsSet.isEmpty) continue;
      final group = _groupOf(key);
      final fpsList = [...fpsSet]..sort();
      final bucketKey = '$group@${fpsList.map(_fpsLabel).join('/')}';
      final bucket = steppedGroups[bucketKey] ??= (
        group: group,
        fpsList: fpsList,
        keys: <String>{},
      );
      bucket.keys.add(key);
    }

    for (final (:group, :fpsList, :keys) in steppedGroups.values) {
      final maxFps = fpsList.last;
      final gridLabel = fpsList.map(_fpsLabel).join('/');
      final limit = elementLimits?.groups[group];
      final grid = _Tally();
      final other = _Tally();
      for (final run in runs) {
        final allSteps = buildMotionJumpSteps(
          run.poses,
          group,
          limit: limit,
          distance: (a, b) => _steppedGroupDistance(group, keys, a, b),
        );
        final gridSteps = <JumpStep>[];
        final gridTimes = <double>[];
        final otherSteps = <JumpStep>[];
        final otherTimes = <double>[];
        for (var i = 0; i < allSteps.length; i += 1) {
          final step = allSteps[i];
          final tPrev = run.times[i];
          final tNext = run.times[i + 1];
          if (dropped.contains(tNext)) continue;
          if (fpsList.any(
            (fps) => gridIndex(tNext, fps) != gridIndex(tPrev, fps),
          )) {
            gridSteps.add(
              JumpStep(
                size: step.size,
                frameLength: 60 / maxFps,
                allowed: step.allowed,
              ),
            );
            gridTimes.add(tNext);
          } else {
            otherSteps.add(step);
            otherTimes.add(tNext);
          }
        }
        grid.addAll(gridSteps, gridTimes);
        other.addAll(otherSteps, otherTimes);
      }
      if (grid.count > 0) {
        findings.add(
          grid.line(name, group, passName, ' on the $gridLabel fps grid'),
        );
      }
      if (other.count > 0) findings.add(other.line(name, group, passName));
    }
  }
  return findings;
}

// ---------------------------------------------------------------------------------------------------
// Comparing passes.

({String key, double diff})? _poseDiff(
  Pose a,
  Pose b, {
  Map<String, double>? wrapPeriods,
}) {
  ({String key, double diff})? worst;
  for (final key in {...a.keys, ...b.keys}) {
    final va = _keyValue(a, key);
    final vb = _keyValue(b, key);
    final period = wrapPeriods?[key];
    final double diff;
    final bool close;
    if (period != null && period.isFinite && period > 0) {
      final raw = (va - vb).abs() % period;
      diff = math.min(raw, period - raw);
      close = diff <= math.max(_nearTolerance, _nearTolerance * period);
    } else {
      diff = (va - vb).abs();
      close = _near(va, vb);
    }
    if (!close) {
      if (worst == null || diff > worst.diff) worst = (key: key, diff: diff);
    }
  }
  return worst;
}

final class _Difference {
  int count = 0;
  double largest = 0;
  double firstTime = 0;
  String key = '';
  String? missingIn;
}

void _noteMissing(
  Map<String, _Difference> byElement,
  String name,
  String missingIn,
  double time,
) {
  final known = byElement[name];
  final entry = known ?? (_Difference()..firstTime = time);
  entry.count += 1;
  entry.missingIn = missingIn;
  byElement[name] = entry;
}

void _noteDiff(
  Map<String, _Difference> byElement,
  String name,
  ({String key, double diff}) diff,
  double time,
) {
  final known = byElement[name];
  final entry = known ?? (_Difference()..firstTime = time);
  final before = entry.largest;
  entry.count += 1;
  entry.largest = math.max(before, diff.diff);
  entry.key = known == null || diff.diff >= before ? diff.key : entry.key;
  entry.missingIn = null;
  byElement[name] = entry;
}

List<String> _collectSettledOff(_PassResult slow, _PassResult overlapping) {
  final byElement = <String, _Difference>{};
  final bursts = math.max(slow.burstEnds.length, overlapping.burstEnds.length);
  for (var b = 0; b < bursts; b += 1) {
    final sEnd = b < slow.burstEnds.length ? slow.burstEnds[b] : null;
    final oEnd = b < overlapping.burstEnds.length
        ? overlapping.burstEnds[b]
        : null;
    final sMap = sEnd?.poses ?? const <String, Pose>{};
    final oMap = oEnd?.poses ?? const <String, Pose>{};
    for (final name in {...sMap.keys, ...oMap.keys}) {
      if ((sEnd?.moving.contains(name) ?? false) ||
          (oEnd?.moving.contains(name) ?? false)) {
        continue;
      }
      final sPose = sMap[name];
      final oPose = oMap[name];
      if (sPose == null || oPose == null) {
        _noteMissing(
          byElement,
          name,
          oPose == null ? 'overlapping' : 'slow',
          0,
        );
        continue;
      }
      final slowWrap = slow.wrappedKeys[name];
      final overlapWrap = overlapping.wrappedKeys[name];
      final Map<String, double>? wrapPeriods =
          (slowWrap == null && overlapWrap == null)
          ? null
          : {...?slowWrap, ...?overlapWrap};
      final diff = _poseDiff(oPose, sPose, wrapPeriods: wrapPeriods);
      if (diff != null) _noteDiff(byElement, name, diff, 0);
    }
  }
  return [
    for (final MapEntry(key: name, value: info) in byElement.entries)
      info.missingIn != null
          ? '$name settled off: missing in ${info.missingIn} pass'
          : '$name settled off on ${info.key} (${info.count} '
                '${info.count == 1 ? 'burst' : 'bursts'}, largest ${formatNumber(info.largest)})',
  ];
}

List<String> _collectFrameRate(_PassResult overlapping, _PassResult halfRate) {
  final byElement = <String, _Difference>{};
  final sharedCount = math.min(
    (overlapping.frames.length + 1) ~/ 2,
    halfRate.frames.length,
  );
  for (var m = 0; m < sharedCount; m += 1) {
    if (m * 2 >= overlapping.frames.length) continue;
    final f60 = overlapping.frames[m * 2];
    final f30 = halfRate.frames[m];
    for (final name in {...f60.poses.keys, ...f30.poses.keys}) {
      final p60 = f60.poses[name];
      final p30 = f30.poses[name];
      if (p60 == null || p30 == null) {
        _noteMissing(
          byElement,
          name,
          p30 == null ? 'half-rate' : 'overlapping',
          f60.time,
        );
        continue;
      }
      final diff = _poseDiff(p30, p60);
      if (diff != null) _noteDiff(byElement, name, diff, f60.time);
    }
  }
  return [
    for (final MapEntry(key: name, value: info) in byElement.entries)
      info.missingIn != null
          ? '$name differs at half rate: missing in ${info.missingIn} pass at '
                '${info.firstTime.round()} ms'
          : '$name differs at half rate on ${info.key} (${info.count} '
                '${info.count == 1 ? 'frame' : 'frames'}, largest ${formatNumber(info.largest)}, '
                'first at ${info.firstTime.round()} ms)',
  ];
}

/// Runs [motion] through three passes on a manual clock under [policy] and reports what would look
/// wrong on screen.
///
/// - **slow:** each step of a burst waits for the motion to rest (up to `settle`) first.
/// - **overlapping:** the steps come at their script times, so motions overlap.
/// - **half rate:** the overlapping pass's calls again, drawn at 30 fps.
///
/// It reports jumps in the slow and overlapping passes, elements that settle somewhere else when
/// inputs overlap, and poses that differ at half the frame rate.
MotionReport checkMotion(
  Motion motion,
  MotionScript script, {
  MotionPolicy policy = MotionPolicy.full,
}) {
  final slow = _runPass(
    motion,
    _ScriptPlan(script.bursts, slow: true, settle: script.settle),
    fps: 60,
    recordProbes: false,
    policy: policy,
  );
  final overlapping = _runPass(
    motion,
    _ScriptPlan(script.bursts, slow: false, settle: script.settle),
    fps: 60,
    recordProbes: true,
    policy: policy,
  );
  final halfRate = _runPass(
    motion,
    _CallsPlan(overlapping.actions, overlapping.burstEndTimes),
    fps: 30,
    recordProbes: false,
    policy: policy,
  );

  final errorSet = <String>{
    ...slow.errors,
    ...overlapping.errors,
    ...halfRate.errors,
  };
  final limits = script.limits;
  if (limits != null && errorSet.isEmpty) {
    for (final limitName in limits.keys) {
      if (!slow.seenBaseNames.contains(limitName) &&
          !overlapping.seenBaseNames.contains(limitName) &&
          !halfRate.seenBaseNames.contains(limitName)) {
        errorSet.add(
          'limits names "$limitName", which matched no element in any pass',
        );
      }
    }
  }

  final errors = [...errorSet];
  final jumps = [
    ..._collectJumps(slow, 'slow', limits),
    ..._collectJumps(overlapping, 'overlapping', limits),
  ];
  final settledOff = _collectSettledOff(slow, overlapping);
  final frameRate = _collectFrameRate(overlapping, halfRate);
  final stillMoving = [
    ...{...slow.stillMoving, ...overlapping.stillMoving},
  ];
  return MotionReport(
    clean:
        errors.isEmpty &&
        jumps.isEmpty &&
        settledOff.isEmpty &&
        frameRate.isEmpty,
    jumps: jumps,
    settledOff: settledOff,
    frameRate: frameRate,
    errors: errors,
    stillMoving: stillMoving,
    probes: overlapping.probes,
    runs: overlapping.runs,
  );
}
