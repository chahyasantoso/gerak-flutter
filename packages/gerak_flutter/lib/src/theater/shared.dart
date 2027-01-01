import 'package:gerak/gerak.dart' show Engine, Pose;
import 'package:gerak/theater.dart';

import '../widget.dart';

/// Numbers with a place in every state and nothing to show, such as how far a page is open.
///
/// Built on a [Choreography] with one [Role]. Read its values with [read], or listen to [node]
/// with `Painted` or `Posed`.
final class Shared<S> {
  final Engine<Object?> _engine;
  final Role<S, Never> _role;
  late final GerakNode _node;
  late final Choreography<S, Never, Object?> _choreography;
  bool _disposed = false;
  bool _nodeDisposed = false;

  /// Creates a [Shared] value called [name] on [engine], starting at [state].
  Shared(
    Engine<Object?> engine,
    String name, {
    required S state,
    required Pose Function(S state) at,
    Go Function(S from, S to)? go,
    Pose? Function(S state, double now)? timed,
  }) : _engine = engine,
       _role = Role<S, Never>(
         name,
         at: at,
         go: go ?? _defaultGo,
         timed: timed,
       ) {
    _choreography = Choreography<S, Never, Object?>(
      engine,
      node: (nodeName) =>
          _node = GerakNode(name: nodeName, onRemoved: _disposeNode),
      state: state,
      roles: [_role],
    );
  }

  void _disposeNode(GerakNode node) {
    if (_nodeDisposed) return;
    _nodeDisposed = true;
    node.dispose();
  }

  static Go _defaultGo(Object? from, Object? to) => Go.settle;

  /// The [GerakNode] that holds the current numbers.
  GerakNode get node => _node;

  /// The number written for [key], or its rest value while none was written.
  double read(String key) => _node.read(key);

  /// Updates the state and moves the numbers to their new place.
  void show(S state) {
    if (_disposed) return;
    _choreography.show(state, [_role]);
  }

  /// Removes the element from the engine and disposes [node].
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _choreography.clear();
    if (_engine.disposed) {
      _disposeNode(_node);
    }
  }
}
