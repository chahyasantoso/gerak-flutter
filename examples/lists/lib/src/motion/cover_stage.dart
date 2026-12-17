import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:flutter/widgets.dart' show ScrollController;
import 'package:gerak/moves.dart';

import '../domain/list_geometry.dart';
import 'stoppable_clock.dart';

/// Where one cover flow item sits: its index in the list, and the list's viewport height.
final class CoverSlot {
  final int index;
  final double viewport;
  final ListGeometry geometry;

  const CoverSlot(this.index, this.viewport, this.geometry);
}

/// Poses a cover flow item by the list's scroll: `t` is the scroll offset in px.
final coverPose = Move<CoverSlot>(
  (t, start, slot, world) => slot.geometry.poseAt(
    slot.geometry.distance(slot.index, t),
    slot.viewport,
  ),
  name: 'coverPose',
);

/// The cover flow's motion. The `ListView` lays its items out and scrolls them as usual; this stage
/// only paints over that. The scroll offset is a gerak value, and each built item runs [coverPose]
/// driven by it, so its tilt, size and fade follow its distance to the middle every frame, and stop
/// when the scroll stops.
final class CoverStage {
  final ListGeometry geometry;
  final StoppableClock _clock;
  final WidgetWriter _writer = WidgetWriter();
  late final Engine<Object> _engine;
  late final Value _offset;
  double _viewport = 600;
  final Map<int, _CoverTile> _tiles = {};

  /// The bar above the list that fills with how far it has scrolled.
  final GerakNode progressNode = GerakNode(name: 'cover progress');
  late final GerakElement<Object> _progress;
  ScrollValue? _following;

  CoverStage({required Clock clock, required this.geometry})
    : _clock = StoppableClock(clock) {
    _engine = createEngine(clock: _clock, writer: _writer);
    _offset = _engine.value(0);
    _progress = _engine.element(progressNode, const {'scaleX': 0});
  }

  /// Fills the progress bar from [controller]'s share of its scroll range, 0 at the top and 1 at
  /// the bottom: a [scrollValue] drives a one-unit [easeTo], so the bar stops when the list does.
  /// Returns the scroll value for a [ScrollValueRefresh] around the list. Following another
  /// controller stops the one before.
  ScrollValue follow(ScrollController controller) {
    _following?.stop();
    final scroll = scrollValue(_engine, controller);
    _following = scroll;
    _progress.run(
      easeTo,
      const EaseToParams(to: {'scaleX': 1}, ms: 1, ease: Eases.linear),
      time: scroll.value,
    );
    return scroll;
  }

  /// Stops following [scroll], if it is the one followed.
  void unfollow(ScrollValue scroll) {
    if (!identical(_following, scroll)) return;
    scroll.stop();
    _following = null;
  }

  /// The scroll offset the poses show, in px.
  double get offset => _offset.current;

  /// The node for item [id], shown at [index].
  GerakNode attach(int id, int index) {
    final known = _tiles[id];
    if (known != null) {
      // A second widget for the same item: both share the node until the last lets go.
      known.users++;
      place(id, index);
      return known.node;
    }
    final node = GerakNode(name: 'cover $id');
    final slot = CoverSlot(index, _viewport, geometry);
    final element = _engine.element(
      node,
      geometry.poseAt(geometry.distance(index, offset), _viewport),
    );
    _tiles[id] = _CoverTile(
      node,
      element,
      element.run(coverPose, slot, time: _offset),
      index,
    );
    return node;
  }

  /// Item [id] is shown at [index] now, as after an item above it came or went.
  void place(int id, int index) {
    final tile = _tiles[id];
    if (tile == null || tile.index == index) return;
    tile.index = index;
    tile.run.change(CoverSlot(index, _viewport, geometry));
  }

  void detach(int id) {
    final tile = _tiles[id];
    if (tile == null || --tile.users > 0) return;
    _tiles.remove(id);
    tile.element.remove();
  }

  /// The list scrolled to [offset] px.
  void scrollTo(double offset) => _offset.set(offset);

  /// The list's viewport is [viewport] px tall now.
  void resize(double viewport) {
    if (viewport == _viewport) return;
    _viewport = viewport;
    for (final tile in _tiles.values) {
      tile.run.change(CoverSlot(tile.index, viewport, geometry));
    }
  }

  void dispose() {
    _following?.stop();
    _clock.stop();
    _writer.dispose();
  }
}

final class _CoverTile {
  final GerakNode node;
  final GerakElement<Object> element;
  final Run<CoverSlot> run;
  int index;
  int users = 1;

  _CoverTile(this.node, this.element, this.run, this.index);
}
