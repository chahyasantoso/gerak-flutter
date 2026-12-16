import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;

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
    final node = GerakNode(name: name, onRemoved: _disposeNode);
    final element = engine.element(node as N, rest);
    _leaves.add(() => leave == null ? element.remove() : leave(element));
    return element;
  }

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

/// The [GerakNode] of an element made for widgets, as [GerakOwner.own] makes them.
extension GerakElementNode on GerakElement<Object?> {
  /// This element's node, for its [Moved] widget. Throws when the node is not a [GerakNode].
  GerakNode get gerakNode => node! as GerakNode;
}
