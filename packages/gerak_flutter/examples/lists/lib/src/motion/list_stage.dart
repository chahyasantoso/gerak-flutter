import 'dart:async';

import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/lists_effect.dart';
import '../domain/lists_event.dart';
import '../domain/lists_state.dart';
import 'lists_motion.dart';
import 'stoppable_clock.dart';

/// The animated list's motion. A `ListView` builds and disposes its items as they scroll in and out;
/// each item's State asks this stage for a node when it is made and gives it back when it is
/// disposed. The first time an item is built it springs in from the side, items built together
/// coming in one after another. A deleted item is thrown out, and when its exit ends the stage sends
/// [ItemGone] so the machine takes it out of the list. The items around it then spring from where
/// they were drawn into their new places, so nothing jumps. A shuffle uses `relayout`: every item on
/// screen glides from its old slot to its new one.
final class ListStage implements ListsMotion {
  final StoppableClock _clock;

  /// Each item's height in the list, in px: how far a neighbour moves when an item comes or goes.
  final double extent;

  /// The gap between items coming in together, in ms.
  final double cascade;

  final WidgetWriter _writer = WidgetWriter();
  late final Engine<Object> _engine;
  final Map<int, _Tile> _tiles = {};
  final Set<int> _entered = {};
  final Map<int, SendEvent> _leaving = {};
  int _batch = 0;
  bool _batchQueued = false;

  ListStage({required Clock clock, required this.extent, this.cascade = 45})
    : _clock = StoppableClock(clock) {
    _engine = createEngine(clock: _clock, writer: _writer);
  }

  /// The node for item [id]'s widget, made now. It springs in if the item has not been shown yet.
  GerakNode attach(int id) {
    final known = _tiles[id];
    if (known != null) {
      // A second widget for the same item, as for a moment while a list moves an item to another
      // index: both share the node until the last lets go.
      known.users++;
      return known.node;
    }
    final node = GerakNode(name: 'item $id', onRemoved: _removed);
    final GerakElement<Object> element;
    if (_entered.add(id)) {
      element = _engine.element(node, const {'x': 56, 'opacity': 0})
        ..run(
          springTo,
          const SpringToParams(
            to: {'x': 0, 'opacity': 1},
            stiffness: 260,
            damping: 24,
          ),
          at: _clock.now() + _nextInBatch() * cascade,
        );
    } else {
      element = _engine.element(node, const {'x': 0, 'opacity': 1});
    }
    element.lane('slide', mode: LaneMode.add);
    _tiles[id] = _Tile(node, element);
    return node;
  }

  /// Item [id]'s widget is gone: its element goes too. An item on its way out finishes its throw
  /// unseen, then is reported gone.
  void detach(int id) {
    final tile = _tiles[id];
    if (tile == null || --tile.users > 0) return;
    _tiles.remove(id);
    tile.element.remove();
  }

  /// Whether item [id] has a node now.
  bool has(int id) => _tiles.containsKey(id);

  @override
  void play(ListsEffect effect, SendEvent send) {
    switch (effect) {
      case SectionShown(section: Section.animated):
        // Coming back to the list plays its entrance again.
        _entered.clear();
      case ItemLeaving(:final id):
        final tile = _tiles[id];
        if (tile == null) {
          // Not on screen, so nothing to throw: it is gone now.
          scheduleMicrotask(() => send(ItemGone(id)));
          return;
        }
        _leaving[id] = send;
        tile.element.removeWith(
          throwOut,
          const ThrowOutParams(
            vx: 520,
            vy: -320,
            gravity: 1500,
            spin: 40,
            ms: 480,
          ),
        );
      case ItemRemoved(:final below):
        // Each item below is laid out one place higher now; start it where it was and let it rise.
        _shift(below, extent);
      case ItemAdded(:final below):
        _shift(below, -extent);
      case ItemsReordered():
        // The list rebuilds in the new order once the controller tells its listeners, right after
        // this, so the change itself is empty: relayout measures each item now and lets it glide
        // from here to wherever the next layout puts it.
        relayout(
          [for (final tile in _tiles.values) tile.element],
          () {},
          stiffness: 240,
          damping: 26,
        );
      case Unchanged() || SectionShown():
        return;
    }
  }

  void _shift(List<int> ids, double y) {
    for (final id in ids) {
      _tiles[id]?.element.run(
        shift,
        ShiftParams(y: y, stiffness: 300, damping: 30),
        lane: 'slide',
      );
    }
    // The list lays these items out in their new places in this very frame, but the engine's next
    // tick is a frame away. Write the offsets now, so they are never drawn in the new place first.
    _engine.draw();
  }

  /// The engine took [node] out: after a throw, or when its widget was disposed.
  void _removed(GerakNode node) {
    final id = int.parse(node.name.substring('item '.length));
    _tiles.remove(id);
    final send = _leaving.remove(id);
    // Not inside the engine's tick or a widget's dispose: the machine's step rebuilds the list.
    if (send != null) scheduleMicrotask(() => send(ItemGone(id)));
  }

  /// This item's place among items made in the same moment, so they come in one by one.
  int _nextInBatch() {
    if (!_batchQueued) {
      _batchQueued = true;
      scheduleMicrotask(() {
        _batchQueued = false;
        _batch = 0;
      });
    }
    return _batch++;
  }

  void dispose() {
    _clock.stop();
    _writer.dispose();
  }
}

final class _Tile {
  final GerakNode node;
  final GerakElement<Object> element;
  int users = 1;

  _Tile(this.node, this.element);
}
