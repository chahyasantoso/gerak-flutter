import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Engine;
import 'package:gerak/theater.dart';

import '../frame_log.dart';
import '../stage.dart';
import '../widget.dart';
import 'prop.dart';

/// Shows a list of [Prop]s in a [Stack], moving each one to its place for [state].
///
/// It decides nothing; the rules stay in [Choreography]. Each prop is shown in a [Moved] with a
/// repaint boundary so moving props paint and build nothing. A prop that leaves stays in the tree
/// until its node is removed, in front of what it was in front of.
class GerakTheater<S, E> extends StatefulWidget {
  /// The engine that drives the props. When omitted, reads from the nearest [GerakStageScope].
  final Engine<Object?>? engine;

  /// The current state of the screen.
  final S state;

  /// Optional stream of effects handed to [Choreography.tell].
  final Stream<E>? effects;

  /// The props to show, ordered back to front.
  final List<Prop<S, E>> props;

  /// Hears of each change of [state], as `Packing > OnItsWay`, and so measures how even it is drawn
  /// and what is still drawn after it. New data in the same kind of state is no change.
  final FrameLog? frames;

  /// How the [Stack] aligns its children. Defaults to [Alignment.center].
  final AlignmentGeometry alignment;

  /// How non-positioned children are sized in the [Stack]. Defaults to [StackFit.loose].
  final StackFit fit;

  /// Creates a [GerakTheater] for [state] and [props].
  const GerakTheater({
    super.key,
    this.engine,
    required this.state,
    this.effects,
    required this.props,
    this.frames,
    this.alignment = Alignment.center,
    this.fit = StackFit.loose,
  }) : assert(
         S != dynamic,
         'say which states it has: GerakTheater<MyState, MyEffect>, Never for no effects',
       );

  /// Returns the [GerakNode] of the enclosing [Prop], so [Painted] and [Posed] inside a prop can
  /// read its numbers.
  static GerakNode nodeOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_PropNode>();
    assert(
      scope != null,
      'GerakTheater.nodeOf: no Prop above this context. Call it inside a Prop child of GerakTheater.',
    );
    return scope!.node;
  }

  @override
  State<GerakTheater<S, E>> createState() => _GerakTheaterState<S, E>();
}

final class _PropNode extends InheritedWidget {
  final GerakNode node;

  const _PropNode({required this.node, required super.child});

  @override
  bool updateShouldNotify(_PropNode oldWidget) =>
      !identical(oldWidget.node, node);
}

final class _Slot {
  final String name;
  final GerakNode node;
  Widget child;

  _Slot({required this.name, required this.node, required this.child});
}

class _GerakTheaterState<S, E> extends State<GerakTheater<S, E>> {
  Engine<Object?>? _engine;
  Choreography<S, E, Object?>? _choreography;
  StreamSubscription<E>? _effectSub;
  final Set<GerakNode> _liveNodes = Set<GerakNode>.identity();
  List<_Slot> _slots = [];
  bool _closing = false;
  bool _updating = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final engine = widget.engine ?? GerakStageScope.of(context).engine;
    if (_engine == null) {
      _start(engine);
    } else if (!identical(engine, _engine)) {
      _stop();
      _start(engine);
    }
  }

  @override
  void didUpdateWidget(GerakTheater<S, E> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final engine = widget.engine ?? GerakStageScope.of(context).engine;
    if (!identical(engine, _engine)) {
      _stop();
      _start(engine);
      return;
    }
    if (widget.effects != oldWidget.effects) {
      _effectSub?.cancel();
      _effectSub = widget.effects?.listen(_onEffect);
    }
    final from = _kindOf(oldWidget.state), to = _kindOf(widget.state);
    if (from != to) widget.frames?.change('$from > $to');
    _updating = true;
    try {
      _choreography!.show(widget.state, widget.props);
      _syncSlots();
    } finally {
      _updating = false;
    }
  }

  /// What a state is called in the log: without its data, so that a change is one row of the table.
  static String _kindOf(Object? state) =>
      state is Enum ? state.name : '${state.runtimeType}';

  void _start(Engine<Object?> engine) {
    _engine = engine;
    _updating = true;
    try {
      _choreography = Choreography<S, E, Object?>(
        engine,
        node: _makeNode,
        state: widget.state,
        roles: widget.props,
      );
      _syncSlots();
    } finally {
      _updating = false;
    }
    _effectSub = widget.effects?.listen(_onEffect);
  }

  void _stop() {
    _effectSub?.cancel();
    _effectSub = null;
    final wasClosing = _closing;
    _closing = true;
    try {
      final engineDisposed = _engine?.disposed ?? true;
      _choreography?.clear();
      _choreography = null;
      if (engineDisposed) {
        for (final node in [..._liveNodes]) {
          node.dispose();
        }
        _liveNodes.clear();
      }
      _slots = [];
    } finally {
      _closing = wasClosing;
    }
  }

  void _onEffect(E effect) {
    _choreography?.tell(effect);
  }

  GerakNode _makeNode(String name) {
    final node = GerakNode(name: name, onRemoved: _onRemoved);
    _liveNodes.add(node);
    return node;
  }

  void _onRemoved(GerakNode node) {
    if (_liveNodes.remove(node)) {
      node.dispose();
    }
    if (_closing || !mounted) return;
    final before = _slots.length;
    _slots.removeWhere((slot) => identical(slot.node, node));
    if (_slots.length != before && !_updating) {
      setState(() {});
    }
  }

  void _syncSlots() {
    final choreography = _choreography!;
    final previousByNode = Map<GerakNode, _Slot>.identity();
    for (final slot in _slots) {
      previousByNode[slot.node] = slot;
    }

    final presentNodes = Set<GerakNode>.identity();
    final next = <_Slot>[];
    for (final prop in widget.props) {
      final node = choreography.nodeOf(prop.name) as GerakNode?;
      if (node == null) continue;
      presentNodes.add(node);
      final existing = previousByNode[node];
      if (existing != null) {
        existing.child = prop.child;
        next.add(existing);
      } else {
        next.add(_Slot(name: prop.name, node: node, child: prop.child));
      }
    }

    // Keep each leaving slot in front of whatever it was in front of.
    GerakNode? anchor;
    for (final slot in _slots) {
      if (presentNodes.contains(slot.node)) {
        anchor = slot.node;
        continue;
      }
      if (slot.node.state == NodeState.removed) continue;
      final index = anchor == null
          ? 0
          : next.indexWhere((it) => identical(it.node, anchor)) + 1;
      next.insert(index, slot);
      anchor = slot.node;
    }

    _slots = next;
  }

  @override
  void dispose() {
    _closing = true;
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: widget.alignment,
      fit: widget.fit,
      clipBehavior: Clip.none,
      children: [
        for (final slot in _slots)
          Moved(
            key: ObjectKey(slot.node),
            node: slot.node,
            repaintBoundary: true,
            child: _PropNode(node: slot.node, child: slot.child),
          ),
      ],
    );
  }
}
