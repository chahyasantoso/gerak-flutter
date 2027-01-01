import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart' show SpringOptions;
import 'package:gerak/tools.dart' show MotionScene;

import 'widget.dart';

/// Gives a [State] elements that live as long as it does.
///
/// [own] makes a [GerakNode] and its element in an engine. When the widget is disposed, each
/// element is removed, by its `leave` if given (as with an exit move), and each node is disposed
/// once the engine lets go of it, after any exit. So a node is never written after it is disposed, and never
/// left behind.
///
/// ```dart
/// class _BadgeState extends State<Badge> with GerakOwner<Badge> {
///   late final _badge = own(engine, const {'scale': 0}, name: 'badge');
///
///   @override
///   Widget build(BuildContext context) =>
///       Moved(node: _badge.gerakNode, child: Text('${widget.count}'));
/// }
/// ```
mixin GerakOwner<T extends StatefulWidget> on State<T> {
  final List<void Function()> _leaves = [];

  /// A new node at [rest] in [engine], named [name], removed when this widget is disposed: by
  /// [leave] when given, which must remove it, as `(e) => e.removeWith(fadeOut, ...)` does.
  GerakElement<N> own<N extends Object?>(
    Engine<N> engine,
    Pose rest, {
    String name = '',
    void Function(GerakElement<N> element)? leave,
  }) {
    final node = ownNode(name: name);
    final element = engine.element(node as N, rest);
    _leaves.add(() => leave == null ? element.remove() : leave(element));
    return element;
  }

  /// A [GerakNode] named [name] that disposes itself when its engine element removes it.
  GerakNode ownNode({String name = ''}) =>
      GerakNode(name: name, onRemoved: _disposeNode);

  /// A [MotionScene] on [engine] using [resolve] whose created elements are removed when this
  /// widget is disposed, by [leave] when given.
  MotionScene<N> ownScene<N extends Object?>(
    Engine<N> engine,
    N Function(String name, Map<String, Object?>? props) resolve, {
    void Function(GerakElement<N> element)? leave,
  }) => _OwnedScene<N>(_OwnedEngine<N>(engine, _leaves, leave), resolve);

  @override
  void dispose() {
    for (final leave in _leaves) {
      leave();
    }
    _leaves.clear();
    super.dispose();
  }
}

void _disposeNode(GerakNode node) => node.dispose();

final class _OwnedScene<N> implements MotionScene<N> {
  @override
  final Engine<N> engine;
  final N Function(String name, Map<String, Object?>? props) _resolve;
  const _OwnedScene(this.engine, this._resolve);

  @override
  bool get calm => engine.policy.isReduced;

  @override
  N node(String name, [Map<String, Object?>? props]) => _resolve(name, props);
}

final class _OwnedEngine<N> implements Engine<N> {
  final Engine<N> _engine;
  final List<void Function()> _leaves;
  final void Function(GerakElement<N> element)? _leave;
  const _OwnedEngine(this._engine, this._leaves, this._leave);

  @override
  GerakElement<N> element(N node, Pose rest) {
    final made = _engine.element(node, rest);
    final leave = _leave;
    _leaves.add(() => leave == null ? made.remove() : leave(made));
    return made;
  }

  @override
  GerakElement<N> derive(
    N node,
    List<GerakElement<N>> inputs,
    Pose Function(List<Pose> poses) fn,
  ) {
    final made = _engine.derive(node, inputs, fn);
    final leave = _leave;
    _leaves.add(() => leave == null ? made.remove() : leave(made));
    return made;
  }

  @override
  Value value(double initial, {double? min, double? max, double? give}) =>
      _engine.value(initial, min: min, max: max, give: give);

  @override
  MotionPolicy get policy => _engine.policy;

  @override
  set policy(MotionPolicy value) => _engine.policy = value;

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
  void Function() onCall(void Function(Call<N> call) listener) =>
      _engine.onCall(listener);

  @override
  bool get debugFrozen => _engine.debugFrozen;

  @override
  set debugFrozen(bool value) => _engine.debugFrozen = value;

  @override
  EngineStats stats() => _engine.stats();

  @override
  List<ElementInspection<N>> inspectAll() => _engine.inspectAll();

  @override
  ElementInspection<N>? inspectNode(Object? node) => _engine.inspectNode(node);

  @override
  void dispose() => _engine.dispose();

  @override
  bool get disposed => _engine.disposed;
}

/// The [GerakNode] of an element made for widgets, as [GerakOwner.own] makes them.
extension GerakElementNode on GerakElement<Object?> {
  /// This element's node, for its [Moved] widget. Throws when the node is not a [GerakNode].
  GerakNode get gerakNode => node! as GerakNode;
}
