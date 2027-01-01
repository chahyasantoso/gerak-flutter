import 'dart:collection';

import 'package:gerak/gerak.dart' show InspectableEngine, Pose;

import '../transform.dart' show numbersOf;
import '../widget.dart';
import 'leaps.dart';

/// What a [MorphBox] draws as a box, whose size and corners are measured on screen.
const _boxKeys = {
  'width',
  'height',
  'radius',
  'radiusTL',
  'radiusTR',
  'radiusBR',
  'radiusBL',
};

/// What tells whether anyone sees the numbers, and is none itself.
const _seenBy = {'opacity', 'inView'};

/// Follows the numbers that painters and builders show, for the scene check: they have no place on
/// screen to measure, so how far one leaps is judged by the range it covers. Not exported.
///
/// It asks the engines for the nodes and not the widgets, as nothing tells which node a painter of
/// the app's own reads.
final class NumberTracks {
  final Map<GerakNode, List<Shown>> _shown = LinkedHashMap.identity();

  /// Whether no node was followed.
  bool get isEmpty => _shown.isEmpty;

  /// Takes in this [frame]. [drawnOf] is how a node is drawn on screen now, where that is known.
  void add(
    Iterable<InspectableEngine> engines, {
    required int frame,
    required double time,
    required Pose? Function(GerakNode node) drawnOf,
  }) {
    for (final engine in engines) {
      if (engine.disposed) continue;
      for (final element in engine.inspectAll()) {
        final Object? node = element.node;
        if (node is! GerakNode || node.writes == 0) continue;
        final drawn = drawnOf(node);
        final numbers = numbersOf(node.pose);
        if (drawn?.containsKey('width') ?? false) {
          numbers.removeWhere((key, _) => _boxKeys.contains(key));
        }
        (_shown[node] ??= []).add(
          Shown(frame, time, {
            ...numbers,
            'opacity': drawn?['opacity'] ?? node.opacity,
            'inView': ?drawn?['inView'],
          }, node.cuts),
        );
      }
    }
  }

  /// The nodes of which a number changed from the frame before [frame] to it.
  Iterable<GerakNode> movingAt(int frame) => [
    for (final MapEntry(key: node, value: shown) in _shown.entries)
      if (shown.length > 1 &&
          shown.last.frame == frame &&
          shown[shown.length - 2].frame == frame - 1 &&
          _differ(shown[shown.length - 2].drawn, shown.last.drawn))
        node,
  ];

  static bool _differ(Pose before, Pose now) => now.entries.any(
    (entry) =>
        !_seenBy.contains(entry.key) &&
        ((before[entry.key] ?? entry.value) - entry.value).abs() > 1e-6,
  );

  /// The jumps of every number that [allowed] doesn't let pass, each node called by [labelOf].
  List<String> jumps({
    required String Function(GerakNode node) labelOf,
    required bool Function(GerakNode node, String key) allowed,
  }) => [
    for (final MapEntry(key: node, value: shown) in _shown.entries)
      for (final key in {for (final frame in shown) ...frame.drawn.keys})
        if (!_seenBy.contains(key) && !allowed(node, key))
          ...leapsIn(labelOf(node), unbrokenRuns(shown), _leapOf(key)),
  ];

  static Leap _leapOf(String key) => (
    distance: (a, b) => switch ((a[key], b[key])) {
      (final from?, final to?) => (to - from).abs(),
      // It came in or went: a painter has its own answer for a number that isn't there.
      _ => 0,
    },
    floor: 0.005,
    jumps: 'number $key jumps',
    blinks: 'number $key is another one for a single frame',
    unit: '',
  );
}
