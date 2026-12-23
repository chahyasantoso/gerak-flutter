import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart';

import 'presence.dart';
import 'stage.dart';
import 'widget.dart';

/// Lifecycle state of a [GerakReorder] interaction.
///
/// Pattern-match exhaustively across [IdleReorder], [LiftedReorder],
/// [DraggingReorder], and [DroppingReorder].
sealed class ReorderState {
  /// Creates a [ReorderState].
  const ReorderState();

  /// Whether an item is currently being dragged along the reorder axis.
  bool get isDragging => switch (this) {
    DraggingReorder() => true,
    IdleReorder() || LiftedReorder() || DroppingReorder() => false,
  };

  /// Whether any reorder interaction (lift, drag, or drop) is currently active.
  bool get isActive => switch (this) {
    IdleReorder() => false,
    LiftedReorder() || DraggingReorder() || DroppingReorder() => true,
  };

  /// The stable key of the active item, or `null` when idle.
  Object? get activeKey => switch (this) {
    IdleReorder() => null,
    LiftedReorder(:final key) ||
    DraggingReorder(:final key) ||
    DroppingReorder(:final key) => key,
  };

  /// Whether [key] is the currently active item in this reorder state.
  bool isActiveKey(Object key) => switch (this) {
    IdleReorder() => false,
    LiftedReorder(key: final active) ||
    DraggingReorder(key: final active) ||
    DroppingReorder(key: final active) => active == key,
  };
}

/// No item is lifted, dragged, or dropping.
final class IdleReorder extends ReorderState {
  /// Creates an [IdleReorder] state.
  const IdleReorder();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is IdleReorder;

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'IdleReorder()';
}

/// The item identified by [key] at [index] has been lifted by a long press and
/// has not yet moved into a drag.
final class LiftedReorder extends ReorderState {
  /// The stable key of the lifted item.
  final Object key;

  /// The list index of the lifted item.
  final int index;

  /// Creates a [LiftedReorder] state for [key] at [index].
  const LiftedReorder({required this.key, required this.index});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LiftedReorder && other.key == key && other.index == index;

  @override
  int get hashCode => Object.hash(runtimeType, key, index);

  @override
  String toString() => 'LiftedReorder(key: $key, index: $index)';
}

/// The item identified by [key] is being dragged from [fromIndex] toward
/// [targetIndex] at [offset] logical pixels along the reorder axis.
final class DraggingReorder extends ReorderState {
  /// The stable key of the dragged item.
  final Object key;

  /// The item's original index when the drag began.
  final int fromIndex;

  /// The slot index the item currently targets.
  final int targetIndex;

  /// Current displacement along the reorder axis in logical pixels from the
  /// item's original slot.
  final double offset;

  /// Creates a [DraggingReorder] state.
  const DraggingReorder({
    required this.key,
    required this.fromIndex,
    required this.targetIndex,
    required this.offset,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DraggingReorder &&
          other.key == key &&
          other.fromIndex == fromIndex &&
          other.targetIndex == targetIndex &&
          other.offset == offset;

  @override
  int get hashCode =>
      Object.hash(runtimeType, key, fromIndex, targetIndex, offset);

  @override
  String toString() =>
      'DraggingReorder(key: $key, fromIndex: $fromIndex, '
      'targetIndex: $targetIndex, offset: $offset)';
}

/// The item identified by [key] has been released and is settling from
/// [fromIndex] into [toIndex].
final class DroppingReorder extends ReorderState {
  /// The stable key of the dropping item.
  final Object key;

  /// The item's original index when the drag began.
  final int fromIndex;

  /// The target index the item is settling into.
  final int toIndex;

  /// Creates a [DroppingReorder] state.
  const DroppingReorder({
    required this.key,
    required this.fromIndex,
    required this.toIndex,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DroppingReorder &&
          other.key == key &&
          other.fromIndex == fromIndex &&
          other.toIndex == toIndex;

  @override
  int get hashCode => Object.hash(runtimeType, key, fromIndex, toIndex);

  @override
  String toString() =>
      'DroppingReorder(key: $key, fromIndex: $fromIndex, toIndex: $toIndex)';
}

/// Called when an item should move from [oldIndex] to [newIndex].
///
/// Both [oldIndex] and [newIndex] are valid indices in `0 <= i < items.length`
/// representing the item's current index and its destination index after
/// removal and re-insertion (`final item = items.removeAt(oldIndex);
/// items.insert(newIndex, item);`).
///
/// It is called as soon as the item is let go, while the item still glides into
/// its slot, so a list left right after a drop keeps the move.
///
/// Change the list before it returns, or return a [Future] that completes once
/// the list has changed, as when the app saves first: the item then waits in
/// its new slot until the future completes, and no other reorder starts. If the
/// list has not changed by then, the item springs back.
typedef ReorderCallback = FutureOr<void> Function(int oldIndex, int newIndex);

/// Returns a concise human-readable label for [item], used to build
/// descriptive WCAG 2.5.7 custom semantics reorder actions (for example
/// `'Move <label> up'` / `'Move <label> down'`).
typedef ReorderItemLabel<T> = String Function(T item);

/// Builds the widget for [item] inside a [GerakReorder], receiving its
/// reorder-driven [node] and [reorder] interaction context.
typedef ReorderItemBuilder<T> = Widget Function(
  BuildContext context,
  T item,
  GerakNode node,
  ReorderItemContext reorder,
);

/// Per-item interaction state and non-drag reorder controls passed to
/// [ReorderItemBuilder].
///
/// Exposes [moveUp], [moveDown], and [moveTo] so applications can provide
/// visible single-pointer or keyboard reorder controls alongside drag-to-reorder
/// (WCAG 2.5.7 Dragging Movements).
final class ReorderItemContext {
  /// The item's current zero-based index in the list. During a drag it stays where it was: the list
  /// changes at the drop.
  final int index;

  /// The place the item is shown at now, for a row that shows its number. During a drag the held item
  /// counts where it would be put down, and each item it has passed one place along.
  final int shownIndex;

  /// The total number of items in the list.
  final int itemCount;

  /// The current [ReorderState] of the enclosing [GerakReorder].
  final ReorderState state;

  /// Whether this specific item is currently lifted or being dragged.
  final bool isLifted;

  /// Moves this item one slot toward the start of the list, or `null` when
  /// [index] is already `0`.
  final VoidCallback? moveUp;

  /// Moves this item one slot toward the end of the list, or `null` when
  /// [index] is already `itemCount - 1`.
  final VoidCallback? moveDown;

  /// Moves this item to a target index clamped into `0 .. itemCount - 1`,
  /// invoking `onReorder(index, target)` when `target != index`.
  final ValueChanged<int> moveTo;

  /// Creates a [ReorderItemContext].
  const ReorderItemContext({
    required this.index,
    int? shownIndex,
    required this.itemCount,
    required this.state,
    required this.isLifted,
    required this.moveUp,
    required this.moveDown,
    required this.moveTo,
  }) : shownIndex = shownIndex ?? index;
}

/// Long-press lift and drag-to-reorder list built on [GerakPresence].
///
/// Pressing and holding an item for [longPressDelay] lifts it with a spring
/// scale to [liftScale], renders [liftShadows] via [DecoratedBox], and paints
/// it above its siblings. Dragging along [scrollDirection] shifts displaced
/// siblings smoothly aside with [springTo] and auto-scrolls an enclosing
/// [Scrollable] (or [scrollController]) when the pointer enters
/// [autoScrollEdgeExtent]. Releasing calls [onReorder] at once and springs the
/// item into its target slot, without a jump when the list changes under it,
/// then returns to [IdleReorder].
///
/// Every item is wrapped in [Semantics] with WCAG 2.5.7 non-drag custom
/// semantics actions (`Move up`/`Move down` or `Move left`/`Move right`), and
/// [ReorderItemContext] exposes [ReorderItemContext.moveUp],
/// [ReorderItemContext.moveDown], and [ReorderItemContext.moveTo] for visible
/// button or keyboard controls.
///
/// Under reduced motion ([reduced] or the engine's [MotionPolicy]), the lift
/// scale pop is skipped and drops snap cleanly while still invoking
/// [onReorder].
class GerakReorder<T> extends StatefulWidget {
  /// Default elevation shadow rendered behind the lifted item.
  static const List<BoxShadow> defaultLiftShadows = [
    BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6)),
  ];

  /// The engine driving item motions. Defaults to the nearest
  /// [GerakStageScope]'s engine.
  final Engine<Object?>? engine;

  /// The ordered items currently displayed.
  final List<T> items;

  /// Returns a stable identity key for each item across updates.
  final PresenceKeyOf<T> itemKey;

  /// Invoked when an item moves from `oldIndex` to `newIndex`, as soon as it is
  /// let go.
  final ReorderCallback onReorder;

  /// Builds the widget for each item.
  final ReorderItemBuilder<T> builder;

  /// The axis along which items are laid out and dragged.
  final Axis scrollDirection;

  /// Optional controller used for edge auto-scrolling. When omitted, falls back
  /// to the enclosing [Scrollable]'s [ScrollPosition], if any.
  final ScrollController? scrollController;

  /// How long a press must be held before lifting an item.
  final Duration longPressDelay;

  /// Scale factor applied to a lifted item when reduced motion is inactive.
  final double liftScale;

  /// Shadows rendered behind the lifted item via [DecoratedBox].
  final List<BoxShadow> liftShadows;

  /// Distance in logical pixels from the viewport's leading or trailing edge
  /// within which edge auto-scrolling activates during a drag.
  final double autoScrollEdgeExtent;

  /// Maximum edge auto-scroll speed in logical pixels per second.
  final double autoScrollSpeed;

  /// Spring token used when lifting an item. Defaults to
  /// [GerakMotion.standardDefaults]'s `spatial.fast`.
  final SpringOptions? liftSpring;

  /// Spring token used when dropping an item back into its slot. Defaults to
  /// [GerakMotion.standardDefaults]'s `spatial.normal`.
  final SpringOptions? dropSpring;

  /// Spring token used for sibling displacement during drag and forwarded to
  /// [GerakPresence.relayoutSpring].
  final SpringOptions? siblingSpring;

  /// Overrides reduced motion. When `null`, follows [engine]'s [MotionPolicy].
  final bool? reduced;

  /// Prefix used when naming item [GerakNode]s for diagnostics and scene checks.
  final String name;

  /// Optional label provider used to produce descriptive WCAG 2.5.7 custom
  /// semantics actions (such as `'Move Task A up'`).
  final ReorderItemLabel<T>? itemLabel;

  /// Optional starting pose for entering items, forwarded to [GerakPresence].
  final PresencePoseBuilder? enterRest;

  /// Optional enter move runner, forwarded to [GerakPresence].
  final PresenceMoveRunner? enter;

  /// Optional exit move runner, forwarded to [GerakPresence].
  final PresenceMoveRunner? exit;

  /// Creates a [GerakReorder] widget for [items].
  const GerakReorder({
    super.key,
    this.engine,
    required this.items,
    required this.itemKey,
    required this.onReorder,
    required this.builder,
    this.scrollDirection = Axis.vertical,
    this.scrollController,
    this.longPressDelay = const Duration(milliseconds: 500),
    this.liftScale = 1.04,
    this.liftShadows = defaultLiftShadows,
    this.autoScrollEdgeExtent = 56,
    this.autoScrollSpeed = 360,
    this.liftSpring,
    this.dropSpring,
    this.siblingSpring,
    this.reduced,
    this.name = 'reorder',
    this.itemLabel,
    this.enterRest,
    this.enter,
    this.exit,
  }) : assert(liftScale > 0),
       assert(autoScrollEdgeExtent >= 0),
       assert(autoScrollSpeed >= 0);

  @override
  State<GerakReorder<T>> createState() => _GerakReorderState<T>();
}

final class _ReorderEntry {
  final Object itemKey;
  final GerakNode reorderNode;
  final GerakElement<Object?> reorderElement;
  final GlobalKey slotKey;

  _ReorderEntry({
    required this.itemKey,
    required this.reorderNode,
    required this.reorderElement,
    required this.slotKey,
  });
}

final class _SlotMetric {
  final Object key;
  final double start;
  final double extent;

  const _SlotMetric({
    required this.key,
    required this.start,
    required this.extent,
  });

  double get center => start + extent / 2;
}

final class _PendingCommit {
  final List<Object> expectedKeys;

  /// How far each item's slot moves along the axis once the list has changed.
  final Map<Object, double> slotShifts;

  const _PendingCommit({required this.expectedKeys, required this.slotShifts});
}

class _GerakReorderState<T> extends State<GerakReorder<T>>
    with SingleTickerProviderStateMixin {
  static const String _dragLane = 'main';
  static const String _liftLane = 'lift';
  static const Pose _restPose = {'x': 0, 'y': 0, 'scale': 1};

  late final Engine<Object?> _engine;
  late final Value _dragOffsetValue;
  late final Ticker _autoScrollTicker;

  bool _initialized = false;
  bool _closing = false;
  bool _suppressPresenceRelayout = false;

  final GlobalKey _listKey = GlobalKey();
  final Map<Object, _ReorderEntry> _entries = {};
  final Map<Object, int> _indexByKey = {};
  List<Object> _lastItemKeys = const [];

  ReorderState _state = const IdleReorder();
  List<_SlotMetric> _slots = const [];
  final Map<Object, double> _siblingTargets = {};
  double _latestSiblingSettles = 0;

  double _dragStartGlobalAxis = 0;
  double _dragStartScrollPixels = 0;
  Offset _lastGlobalPointer = Offset.zero;

  Duration? _lastAutoScrollElapsed;

  void Function()? _cancelDropTimer;
  _PendingCommit? _pendingCommit;

  bool get _reduced => widget.reduced ?? _engine.policy.isReduced;

  String get _axisKey => widget.scrollDirection == Axis.vertical ? 'y' : 'x';

  SpringOptions get _liftSpring =>
      widget.liftSpring ?? GerakMotion.standardDefaults.spatial.fast;

  SpringOptions get _dropSpring =>
      widget.dropSpring ?? GerakMotion.standardDefaults.spatial.normal;

  SpringOptions get _siblingSpring =>
      widget.siblingSpring ?? GerakMotion.standardDefaults.spatial.normal;

  String get _presenceName =>
      widget.name.isEmpty ? 'slot' : '${widget.name} slot';

  String _reorderNodeName(Object key) =>
      widget.name.isEmpty ? '$key' : '${widget.name} $key';

  double _axisOf(Offset offset) =>
      widget.scrollDirection == Axis.vertical ? offset.dy : offset.dx;

  /// Whether items are held away from their slots, for a drag or for a move the
  /// list has not taken in yet.
  bool get _holdsItemsAway => switch (_state) {
    LiftedReorder() || DraggingReorder() => true,
    IdleReorder() || DroppingReorder() => _pendingCommit != null,
  };

  int? get _elevatedIndex {
    final active = _state.activeKey;
    if (active == null) return null;
    return _indexByKey[active];
  }

  bool _isLiftedKey(Object key) => switch (_state) {
    LiftedReorder(key: final active) ||
    DraggingReorder(key: final active) => active == key,
    IdleReorder() || DroppingReorder() => false,
  };

  @override
  void initState() {
    super.initState();
    _autoScrollTicker = createTicker(_onAutoScrollTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _engine = widget.engine ?? GerakStageScope.of(context).engine;
    _dragOffsetValue = _engine.value(0);
    _syncEntries();
    _initialized = true;
  }

  @override
  void didUpdateWidget(GerakReorder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_initialized) return;

    final currentKeys = _readItemKeys();
    final keysChanged = !_sameKeyOrder(_lastItemKeys, currentKeys);
    final axisChanged = oldWidget.scrollDirection != widget.scrollDirection;

    final pending = _pendingCommit;
    if (pending != null && _sameKeyOrder(pending.expectedKeys, currentKeys)) {
      _pendingCommit = null;
      _suppressPresenceRelayout = true;
      _syncEntries();
      if (_state.isActive) {
        _carryIntoNewSlots(pending.slotShifts);
      } else {
        _resetAllReorderOffsets(animate: false);
      }
      _slots = const [];
      _siblingTargets.clear();
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _suppressPresenceRelayout = false;
      });
      return;
    }

    if (axisChanged || (_holdsItemsAway && keysChanged)) {
      _cancelActiveInteraction(animate: false);
    }

    _syncEntries();
  }

  @override
  void dispose() {
    _closing = true;
    _cancelDropTimer?.call();
    _cancelDropTimer = null;
    _stopAutoScroll();
    _autoScrollTicker.dispose();
    if (_initialized) {
      for (final entry in [..._entries.values]) {
        entry.reorderElement.remove(now: true);
      }
      _entries.clear();
    }
    super.dispose();
  }

  void _onReorderNodeRemoved(GerakNode removedNode) {
    if (_closing) {
      removedNode.dispose();
      return;
    }
    // A removed item's widgets move to the leaving layer in this frame, and are attached there with
    // this node before they are built without it, so the node has to outlive the frame.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => removedNode.dispose(),
    );
  }

  List<Object> _readItemKeys() => [
    for (final item in widget.items) widget.itemKey(item),
  ];

  bool _sameKeyOrder(List<Object> a, List<Object> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i += 1) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _syncEntries() {
    final incomingKeys = <Object>{};
    final orderedKeys = <Object>[];
    _indexByKey.clear();

    for (var i = 0; i < widget.items.length; i += 1) {
      final key = widget.itemKey(widget.items[i]);
      final unique = incomingKeys.add(key);
      assert(unique, 'GerakReorder: duplicate itemKey $key in items.');
      orderedKeys.add(key);
      _indexByKey[key] = i;
    }

    final removedKeys = <Object>[
      for (final key in _entries.keys)
        if (!incomingKeys.contains(key)) key,
    ];
    for (final key in removedKeys) {
      final removed = _entries.remove(key);
      _siblingTargets.remove(key);
      removed?.reorderElement.remove(now: true);
    }

    for (final key in orderedKeys) {
      if (_entries.containsKey(key)) continue;
      final node = GerakNode(
        name: _reorderNodeName(key),
        rest: _restPose,
        onRemoved: _onReorderNodeRemoved,
      );
      final element = _engine.element(node, _restPose);
      element.lane(_liftLane, mode: LaneMode.replace);
      _entries[key] = _ReorderEntry(
        itemKey: key,
        reorderNode: node,
        reorderElement: element,
        slotKey: GlobalKey(),
      );
    }

    _lastItemKeys = orderedKeys;
  }

  List<_SlotMetric> _captureSlotMetrics() {
    final listRender = _listKey.currentContext?.findRenderObject();
    if (listRender is! RenderBox ||
        !listRender.attached ||
        !listRender.hasSize) {
      return const [];
    }
    final metrics = <_SlotMetric>[];
    for (final key in _lastItemKeys) {
      final entry = _entries[key];
      final itemRender = entry?.slotKey.currentContext?.findRenderObject();
      if (itemRender is! RenderBox ||
          !itemRender.attached ||
          !itemRender.hasSize) {
        return const [];
      }
      final topLeft = listRender.globalToLocal(
        itemRender.localToGlobal(Offset.zero),
      );
      final start = _axisOf(topLeft);
      final extent = widget.scrollDirection == Axis.vertical
          ? itemRender.size.height
          : itemRender.size.width;
      metrics.add(_SlotMetric(key: key, start: start, extent: extent));
    }
    return metrics;
  }

  /// Keeps every item where it is drawn while its slot moves by [slotShifts],
  /// and lets it glide on from there as fast as it was going.
  void _carryIntoNewSlots(Map<Object, double> slotShifts) {
    if (_closing || _engine.disposed) return;
    final vertical = widget.scrollDirection == Axis.vertical;
    for (final MapEntry(:key, value: entry) in _entries.entries) {
      final slotShift = slotShifts[key] ?? 0;
      if (slotShift == 0) continue;
      entry.reorderElement.run(
        shift,
        ShiftParams(
          x: vertical ? null : -slotShift,
          y: vertical ? -slotShift : null,
          spring: key == _state.activeKey ? _dropSpring : _siblingSpring,
        ),
        lane: _dragLane,
      );
    }
    _engine.draw();
  }

  /// Takes every item back to its slot. Returns when the last one settles, in
  /// ms on the engine's clock.
  double _resetAllReorderOffsets({required bool animate}) {
    if (_closing || _engine.disposed) return 0;
    var settlesAt = _engine.time().current;
    var needsFlush = false;
    for (final entry in _entries.values) {
      final pose = entry.reorderNode.pose;
      final hasOffset = (pose['x'] ?? 0) != 0 || (pose['y'] ?? 0) != 0;
      final hasScale = (pose['scale'] ?? 1) != 1;
      if (animate) {
        if (hasOffset) {
          final run = entry.reorderElement.run(
            springTo,
            SpringToParams(to: const {'x': 0, 'y': 0}, spring: _dropSpring),
            lane: _dragLane,
          );
          settlesAt = math.max(settlesAt, run.settles ?? 0);
        }
        if (hasScale) {
          entry.reorderElement.run(
            springTo,
            SpringToParams(to: const {'scale': 1}, spring: _dropSpring),
            lane: _liftLane,
          );
        }
      } else {
        if (hasOffset) {
          entry.reorderElement.set(const {'x': 0, 'y': 0}, lane: _dragLane);
          final updated = entry.reorderNode.pose;
          if ((updated['x'] ?? 0) != 0 || (updated['y'] ?? 0) != 0) {
            needsFlush = true;
          }
        }
        if (hasScale) {
          entry.reorderElement.set(const {'scale': 1}, lane: _liftLane);
          if ((entry.reorderNode.pose['scale'] ?? 1) != 1) {
            needsFlush = true;
          }
        }
      }
    }
    if (needsFlush && !_engine.disposed) {
      _engine.draw();
    }
    return settlesAt;
  }

  void _cancelActiveInteraction({required bool animate}) {
    _cancelDropTimer?.call();
    _cancelDropTimer = null;
    _stopAutoScroll();
    _pendingCommit = null;
    _slots = const [];
    _siblingTargets.clear();
    _latestSiblingSettles = 0;
    _resetAllReorderOffsets(animate: animate);
    _state = const IdleReorder();
  }

  ScrollPosition? _resolveScrollPosition() {
    final controller = widget.scrollController;
    ScrollPosition? position;
    if (controller != null) {
      if (controller.positions.length == 1) {
        position = controller.position;
      }
    } else {
      position = Scrollable.maybeOf(context)?.position;
    }
    if (position == null) return null;
    if (position.axis != widget.scrollDirection) return null;
    if (!position.hasViewportDimension || !position.hasContentDimensions) {
      return null;
    }
    return position;
  }

  Rect? _resolveViewportRect(ScrollPosition position) {
    final renderObject = position.context.storageContext.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return null;
    }
    final topLeft = renderObject.localToGlobal(Offset.zero);
    return topLeft & renderObject.size;
  }

  bool _isReversed(ScrollPosition position) =>
      position.axisDirection == AxisDirection.up ||
      position.axisDirection == AxisDirection.left;

  double _currentDragOffset(Offset globalPointer) {
    final position = _resolveScrollPosition();
    var scrollDelta = 0.0;
    if (position != null) {
      final deltaPixels = position.pixels - _dragStartScrollPixels;
      scrollDelta = _isReversed(position) ? -deltaPixels : deltaPixels;
    }
    return (_axisOf(globalPointer) - _dragStartGlobalAxis) + scrollDelta;
  }

  double _computeAutoScrollVelocity(
    Offset globalPointer,
    ScrollPosition position,
    Rect viewportRect,
  ) {
    if (widget.autoScrollEdgeExtent <= 0 || widget.autoScrollSpeed <= 0) {
      return 0;
    }
    final viewStart = widget.scrollDirection == Axis.vertical
        ? viewportRect.top
        : viewportRect.left;
    final viewEnd = widget.scrollDirection == Axis.vertical
        ? viewportRect.bottom
        : viewportRect.right;
    final pointer = _axisOf(globalPointer);
    final reversed = _isReversed(position);

    final distFromStart = pointer - viewStart;
    final distFromEnd = viewEnd - pointer;

    if (distFromStart < widget.autoScrollEdgeExtent) {
      final factor =
          ((widget.autoScrollEdgeExtent - distFromStart) /
                  widget.autoScrollEdgeExtent)
              .clamp(0.0, 1.0);
      final direction = reversed ? 1.0 : -1.0;
      final canScroll = direction < 0
          ? position.pixels > position.minScrollExtent
          : position.pixels < position.maxScrollExtent;
      return canScroll ? direction * factor * widget.autoScrollSpeed : 0;
    }

    if (distFromEnd < widget.autoScrollEdgeExtent) {
      final factor =
          ((widget.autoScrollEdgeExtent - distFromEnd) /
                  widget.autoScrollEdgeExtent)
              .clamp(0.0, 1.0);
      final direction = reversed ? -1.0 : 1.0;
      final canScroll = direction > 0
          ? position.pixels < position.maxScrollExtent
          : position.pixels > position.minScrollExtent;
      return canScroll ? direction * factor * widget.autoScrollSpeed : 0;
    }

    return 0;
  }

  void _updateAutoScroll(Offset globalPointer) {
    if (!_state.isDragging) {
      _stopAutoScroll();
      return;
    }
    final position = _resolveScrollPosition();
    final viewport = position == null ? null : _resolveViewportRect(position);
    if (position == null || viewport == null) {
      _stopAutoScroll();
      return;
    }
    final velocity = _computeAutoScrollVelocity(
      globalPointer,
      position,
      viewport,
    );
    if (velocity == 0) {
      _stopAutoScroll();
      return;
    }
    if (!_autoScrollTicker.isActive) {
      _lastAutoScrollElapsed = null;
      _autoScrollTicker.start();
    }
  }

  void _stopAutoScroll() {
    _lastAutoScrollElapsed = null;
    if (_autoScrollTicker.isActive) {
      _autoScrollTicker.stop();
    }
  }

  void _onAutoScrollTick(Duration elapsed) {
    if (_closing || !mounted || !_state.isDragging) {
      _stopAutoScroll();
      return;
    }
    final previous = _lastAutoScrollElapsed;
    _lastAutoScrollElapsed = elapsed;
    if (previous == null) return;

    final dtSeconds = (elapsed - previous).inMicroseconds / 1e6;
    if (dtSeconds <= 0) return;

    final position = _resolveScrollPosition();
    final viewport = position == null ? null : _resolveViewportRect(position);
    if (position == null || viewport == null) {
      _stopAutoScroll();
      return;
    }

    final velocity = _computeAutoScrollVelocity(
      _lastGlobalPointer,
      position,
      viewport,
    );
    if (velocity == 0) {
      _stopAutoScroll();
      return;
    }

    final nextPixels = (position.pixels + velocity * dtSeconds).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((nextPixels - position.pixels).abs() < 1e-6) {
      _stopAutoScroll();
      return;
    }
    position.jumpTo(nextPixels);

    final state = _state;
    if (state is DraggingReorder) {
      _updateDragPosition(state.key, _lastGlobalPointer);
    }
  }

  int _computeTargetIndex(int fromIndex, double offset) {
    if (_slots.isEmpty || fromIndex < 0 || fromIndex >= _slots.length) {
      return fromIndex;
    }
    final from = _slots[fromIndex];
    final draggedCenter = from.center + offset;
    var target = fromIndex;
    if (draggedCenter > from.center) {
      for (var i = fromIndex + 1; i < _slots.length; i += 1) {
        if (draggedCenter >= _slots[i].center) {
          target = i;
        } else {
          break;
        }
      }
    } else if (draggedCenter < from.center) {
      for (var i = fromIndex - 1; i >= 0; i -= 1) {
        if (draggedCenter <= _slots[i].center) {
          target = i;
        } else {
          break;
        }
      }
    }
    return target;
  }

  double _siblingDisplacement(int index, int fromIndex, int targetIndex) {
    if (_slots.isEmpty || fromIndex < 0 || fromIndex >= _slots.length) {
      return 0;
    }
    final draggedExtent = _slots[fromIndex].extent;
    if (fromIndex < targetIndex && index > fromIndex && index <= targetIndex) {
      return -draggedExtent;
    }
    if (fromIndex > targetIndex && index >= targetIndex && index < fromIndex) {
      return draggedExtent;
    }
    return 0;
  }

  double _targetSlotOffset(int fromIndex, int toIndex) {
    if (fromIndex == toIndex ||
        _slots.isEmpty ||
        fromIndex < 0 ||
        fromIndex >= _slots.length ||
        toIndex < 0 ||
        toIndex >= _slots.length) {
      return 0;
    }
    final from = _slots[fromIndex];
    final to = _slots[toIndex];
    if (toIndex > fromIndex) {
      return (to.start + to.extent) - (from.start + from.extent);
    }
    return to.start - from.start;
  }

  void _displaceSiblings(int fromIndex, int targetIndex) {
    final reduced = _reduced;
    final axis = _axisKey;
    for (var i = 0; i < _slots.length; i += 1) {
      if (i == fromIndex) continue;
      final siblingKey = _slots[i].key;
      final desired = _siblingDisplacement(i, fromIndex, targetIndex);
      if ((_siblingTargets[siblingKey] ?? 0) == desired) continue;
      _siblingTargets[siblingKey] = desired;
      final entry = _entries[siblingKey];
      if (entry == null) continue;
      if (reduced) {
        entry.reorderElement.set({axis: desired}, lane: _dragLane);
      } else {
        final run = entry.reorderElement.run(
          springTo,
          SpringToParams(to: {axis: desired}, spring: _siblingSpring),
          lane: _dragLane,
        );
        final settles = run.settles;
        if (settles != null && settles > _latestSiblingSettles) {
          _latestSiblingSettles = settles;
        }
      }
    }
  }

  void _handleLongPressStart(Object key, LongPressStartDetails details) {
    if (_closing || !mounted || _state.isActive || _pendingCommit != null) {
      return;
    }
    final index = _indexByKey[key];
    final entry = _entries[key];
    if (index == null || entry == null) return;

    _slots = _captureSlotMetrics();
    _siblingTargets.clear();
    _latestSiblingSettles = 0;
    _dragStartGlobalAxis = _axisOf(details.globalPosition);
    _dragStartScrollPixels = _resolveScrollPosition()?.pixels ?? 0;
    _lastGlobalPointer = details.globalPosition;
    _dragOffsetValue.set(0, jump: true);

    setState(() {
      _state = LiftedReorder(key: key, index: index);
    });

    if (!_reduced && widget.liftScale != 1.0) {
      entry.reorderElement.run(
        springTo,
        SpringToParams(to: {'scale': widget.liftScale}, spring: _liftSpring),
        lane: _liftLane,
      );
    }
  }

  void _handleLongPressMoveUpdate(
    Object key,
    LongPressMoveUpdateDetails details,
  ) {
    if (_closing || !mounted) return;
    final state = _state;
    if (state is! LiftedReorder && state is! DraggingReorder) return;
    if (!state.isActiveKey(key)) return;

    _lastGlobalPointer = details.globalPosition;
    _updateDragPosition(key, details.globalPosition);
    _updateAutoScroll(details.globalPosition);
  }

  void _updateDragPosition(Object key, Offset globalPointer) {
    final entry = _entries[key];
    if (entry == null) return;

    final state = _state;
    final int fromIndex;
    final bool startingDrag;
    switch (state) {
      case LiftedReorder(:final index):
        fromIndex = index;
        startingDrag = true;
      case DraggingReorder(fromIndex: final origin):
        fromIndex = origin;
        startingDrag = false;
      case IdleReorder() || DroppingReorder():
        return;
    }

    final offset = _currentDragOffset(globalPointer);
    final targetIndex = _computeTargetIndex(fromIndex, offset);

    if (startingDrag) {
      entry.reorderElement.run(
        valueAsPose,
        _axisKey,
        lane: _dragLane,
        time: _dragOffsetValue,
      );
    }
    _dragOffsetValue.set(offset);
    _displaceSiblings(fromIndex, targetIndex);

    final nextState = DraggingReorder(
      key: key,
      fromIndex: fromIndex,
      targetIndex: targetIndex,
      offset: offset,
    );
    if (nextState != _state) {
      setState(() {
        _state = nextState;
      });
    }
  }

  void _handleLongPressEnd(Object key, LongPressEndDetails details) {
    if (_closing || !mounted) return;
    _finishDrop(key);
  }

  void _handleLongPressCancel(Object key) {
    if (_closing || !mounted) return;
    if (!_state.isActiveKey(key)) return;
    _finishDrop(key);
  }

  void _finishDrop(Object key) {
    final state = _state;
    final int fromIndex;
    final int toIndex;
    switch (state) {
      case LiftedReorder(:final index) when state.key == key:
        fromIndex = index;
        toIndex = index;
      case DraggingReorder(fromIndex: final origin, :final targetIndex)
          when state.key == key:
        fromIndex = origin;
        toIndex = targetIndex;
      case IdleReorder() ||
          LiftedReorder() ||
          DraggingReorder() ||
          DroppingReorder():
        return;
    }

    _stopAutoScroll();
    final entry = _entries[key];
    if (entry == null) {
      setState(() {
        _state = const IdleReorder();
      });
      return;
    }

    final targetOffset = _targetSlotOffset(fromIndex, toIndex);
    final reduced = _reduced;

    setState(() {
      _state = DroppingReorder(
        key: key,
        fromIndex: fromIndex,
        toIndex: toIndex,
      );
    });

    if (reduced) {
      entry.reorderElement.set({_axisKey: targetOffset}, lane: _dragLane);
      entry.reorderElement.set(const {'scale': 1}, lane: _liftLane);
      _endDropAt(0);
    } else {
      final posRun = entry.reorderElement.run(
        springTo,
        SpringToParams(to: {_axisKey: targetOffset}, spring: _dropSpring),
        lane: _dragLane,
      );
      final scaleRun = entry.reorderElement.run(
        springTo,
        SpringToParams(to: const {'scale': 1}, spring: _dropSpring),
        lane: _liftLane,
      );
      _endDropAt(
        math.max(
          math.max(posRun.settles ?? 0, scaleRun.settles ?? 0),
          _latestSiblingSettles,
        ),
      );
    }
    _commitDrop(
      fromIndex: fromIndex,
      toIndex: toIndex,
      slotShifts: {..._siblingTargets, key: targetOffset},
    );
  }

  /// Goes back to [IdleReorder] once the items have settled, at [settlesAt] ms
  /// on the engine's clock.
  void _endDropAt(double settlesAt) {
    _cancelDropTimer?.call();
    _cancelDropTimer = null;
    final delayMs = settlesAt - _engine.time().current;
    if (delayMs <= 0) {
      setState(() {
        _state = const IdleReorder();
      });
      return;
    }
    _cancelDropTimer = _engine.after(delayMs, () {
      _cancelDropTimer = null;
      if (_closing || !mounted) return;
      // Settled is close enough to the eye; put every item in its slot exactly.
      if (_pendingCommit == null) _resetAllReorderOffsets(animate: false);
      setState(() {
        _state = const IdleReorder();
      });
    });
  }

  List<Object> _expectedOrderAfter(int fromIndex, int toIndex) {
    final copy = [..._lastItemKeys];
    if (fromIndex < 0 ||
        fromIndex >= copy.length ||
        toIndex < 0 ||
        toIndex >= copy.length) {
      return copy;
    }
    final moved = copy.removeAt(fromIndex);
    copy.insert(toIndex, moved);
    return copy;
  }

  void _commitDrop({
    required int fromIndex,
    required int toIndex,
    required Map<Object, double> slotShifts,
  }) {
    if (fromIndex == toIndex) {
      _slots = const [];
      _siblingTargets.clear();
      _latestSiblingSettles = 0;
      return;
    }

    final commit = _PendingCommit(
      expectedKeys: _expectedOrderAfter(fromIndex, toIndex),
      slotShifts: slotShifts,
    );
    _pendingCommit = commit;
    final FutureOr<void> result;
    try {
      result = widget.onReorder(fromIndex, toIndex);
    } catch (_) {
      _endCommit(commit);
      rethrow;
    }
    if (result is Future<void>) {
      unawaited(result.whenComplete(() => _endCommit(commit)));
    } else {
      _endCommit(commit);
    }
  }

  /// Springs the items back after the next frame, unless [commit]'s new order
  /// has reached the widget by then.
  void _endCommit(_PendingCommit commit) {
    if (_closing || !mounted) return;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (_closing || !mounted || !identical(_pendingCommit, commit)) return;
        // The rows are shown in their old places again.
        setState(() => _pendingCommit = null);
        _slots = const [];
        _siblingTargets.clear();
        _latestSiblingSettles = 0;
        final settlesAt = _resetAllReorderOffsets(animate: !_reduced);
        if (_state.isActive) _endDropAt(settlesAt);
      })
      ..ensureVisualUpdate();
  }

  void _moveItem(int fromIndex, int targetIndex) {
    if (_closing || !mounted || widget.items.isEmpty) return;
    if (_pendingCommit != null) return;
    final clamped = targetIndex.clamp(0, widget.items.length - 1);
    if (clamped == fromIndex) return;
    if (_holdsItemsAway) {
      setState(() {
        _cancelActiveInteraction(animate: false);
      });
    }
    widget.onReorder(fromIndex, clamped);
  }

  /// Where the item at [index] is shown: where a drag would leave it, and once dropped, where it waits
  /// for the list to change.
  int _shownIndex(Object key, int index) {
    if (_pendingCommit case final commit?) {
      final place = commit.expectedKeys.indexOf(key);
      return place < 0 ? index : place;
    }
    switch (_state) {
      case IdleReorder() || LiftedReorder() || DroppingReorder():
        return index;
      case DraggingReorder(
        key: final held,
        :final fromIndex,
        :final targetIndex,
      ):
        if (key == held) return targetIndex;
        if (fromIndex < index && index <= targetIndex) return index - 1;
        if (targetIndex <= index && index < fromIndex) return index + 1;
        return index;
    }
  }

  String _moveActionLabel({required String? itemLabel, required bool forward}) {
    final direction = switch ((widget.scrollDirection, forward)) {
      (Axis.vertical, false) => 'up',
      (Axis.vertical, true) => 'down',
      (Axis.horizontal, false) => 'left',
      (Axis.horizontal, true) => 'right',
    };
    final trimmed = itemLabel?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return 'Move $direction';
    }
    return 'Move $trimmed $direction';
  }

  @override
  Widget build(BuildContext context) {
    final itemCount = widget.items.length;

    return GerakPresence<T>(
      engine: _engine,
      items: widget.items,
      itemKey: widget.itemKey,
      enterRest: widget.enterRest,
      enter: widget.enter,
      exit: widget.exit,
      relayout: !_suppressPresenceRelayout,
      relayoutSpring: widget.siblingSpring,
      reduced: _reduced,
      name: _presenceName,
      layout: (children) => KeyedSubtree(
        key: _listKey,
        child: _ReorderFlex(
          direction: widget.scrollDirection,
          elevatedIndex: _elevatedIndex,
          children: children,
        ),
      ),
      leavingBuilder: (context, item, presenceNode) => widget.builder(
        context,
        item,
        presenceNode,
        ReorderItemContext(
          index: 0,
          itemCount: itemCount,
          state: _state,
          isLifted: false,
          moveUp: null,
          moveDown: null,
          moveTo: (_) {},
        ),
      ),
      builder: (context, item, presenceNode) {
        final key = widget.itemKey(item);
        final index = _indexByKey[key] ?? 0;
        final entry = _entries[key]!;
        final isLifted = _isLiftedKey(key);
        final moveUp = index > 0 ? () => _moveItem(index, index - 1) : null;
        final moveDown = index < itemCount - 1
            ? () => _moveItem(index, index + 1)
            : null;
        void moveTo(int target) => _moveItem(index, target);

        final itemContext = ReorderItemContext(
          index: index,
          shownIndex: _shownIndex(key, index),
          itemCount: itemCount,
          state: _state,
          isLifted: isLifted,
          moveUp: moveUp,
          moveDown: moveDown,
          moveTo: moveTo,
        );

        final label = widget.itemLabel?.call(item);
        final customActions = <CustomSemanticsAction, VoidCallback>{
          CustomSemanticsAction(
            label: _moveActionLabel(itemLabel: label, forward: false),
          ): ?moveUp,
          CustomSemanticsAction(
            label: _moveActionLabel(itemLabel: label, forward: true),
          ): ?moveDown,
        };

        return Moved(
          node: entry.reorderNode,
          child: Semantics(
            key: entry.slotKey,
            container: true,
            customSemanticsActions: customActions.isEmpty
                ? null
                : customActions,
            child: RawGestureDetector(
              key: ValueKey<Duration>(widget.longPressDelay),
              behavior: HitTestBehavior.opaque,
              gestures: <Type, GestureRecognizerFactory>{
                LongPressGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      LongPressGestureRecognizer
                    >(
                      () => LongPressGestureRecognizer(
                        duration: widget.longPressDelay,
                      ),
                      (recognizer) {
                        recognizer.onLongPressStart = (details) =>
                            _handleLongPressStart(key, details);
                        recognizer.onLongPressMoveUpdate = (details) =>
                            _handleLongPressMoveUpdate(key, details);
                        recognizer.onLongPressEnd = (details) =>
                            _handleLongPressEnd(key, details);
                        recognizer.onLongPressCancel = () =>
                            _handleLongPressCancel(key);
                      },
                    ),
              },
              child: DecoratedBox(
                decoration: isLifted && widget.liftShadows.isNotEmpty
                    ? BoxDecoration(boxShadow: widget.liftShadows)
                    : const BoxDecoration(),
                child: widget.builder(
                  context,
                  item,
                  entry.reorderNode,
                  itemContext,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Flex layout that paints [elevatedIndex] above all sibling children without
/// changing child layout order or reparenting subtrees.
final class _ReorderFlex extends MultiChildRenderObjectWidget {
  final Axis direction;
  final int? elevatedIndex;

  const _ReorderFlex({
    required this.direction,
    required this.elevatedIndex,
    required super.children,
  });

  @override
  _RenderReorderFlex createRenderObject(BuildContext context) =>
      _RenderReorderFlex(
        elevatedIndex,
        direction: direction,
        textDirection: Directionality.maybeOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderReorderFlex renderObject,
  ) {
    renderObject
      ..direction = direction
      ..textDirection = Directionality.maybeOf(context)
      ..elevatedIndex = elevatedIndex;
  }
}

final class _RenderReorderFlex extends RenderFlex {
  int? _elevatedIndex;

  _RenderReorderFlex(
    this._elevatedIndex, {
    required super.direction,
    super.textDirection,
  }) : super(
         mainAxisSize: MainAxisSize.min,
         crossAxisAlignment: CrossAxisAlignment.center,
         clipBehavior: Clip.none,
       );

  int? get elevatedIndex => _elevatedIndex;

  set elevatedIndex(int? value) {
    if (_elevatedIndex == value) return;
    _elevatedIndex = value;
    markNeedsPaint();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IntProperty('elevatedIndex', _elevatedIndex));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final elevated = _elevatedIndex;
    if (elevated == null) {
      super.paint(context, offset);
      return;
    }
    RenderBox? elevatedChild;
    var index = 0;
    var child = firstChild;
    while (child != null) {
      final parentData = child.parentData! as FlexParentData;
      if (index == elevated) {
        elevatedChild = child;
      } else {
        context.paintChild(child, parentData.offset + offset);
      }
      child = parentData.nextSibling;
      index += 1;
    }
    if (elevatedChild != null) {
      final parentData = elevatedChild.parentData! as FlexParentData;
      context.paintChild(elevatedChild, parentData.offset + offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final elevated = _elevatedIndex;
    if (elevated == null) {
      return super.hitTestChildren(result, position: position);
    }
    RenderBox? elevatedChild;
    var index = 0;
    var child = firstChild;
    while (child != null) {
      if (index == elevated) {
        elevatedChild = child;
        break;
      }
      final parentData = child.parentData! as FlexParentData;
      child = parentData.nextSibling;
      index += 1;
    }
    if (elevatedChild != null) {
      final parentData = elevatedChild.parentData! as FlexParentData;
      final hit = result.addWithPaintOffset(
        offset: parentData.offset,
        position: position,
        hitTest: (result, transformed) =>
            elevatedChild!.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    child = lastChild;
    while (child != null) {
      final parentData = child.parentData! as FlexParentData;
      if (!identical(child, elevatedChild)) {
        final hit = result.addWithPaintOffset(
          offset: parentData.offset,
          position: position,
          hitTest: (result, transformed) =>
              child!.hitTest(result, position: transformed),
        );
        if (hit) return true;
      }
      child = parentData.previousSibling;
    }
    return false;
  }
}
