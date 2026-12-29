import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart';

import 'stage.dart';
import 'widget.dart';

/// Lifecycle state of an item managed by [GerakPresence] or `SliverGerakPresence`.
sealed class PresenceItemState {
  /// Creates a [PresenceItemState].
  const PresenceItemState();

  /// Whether the item is currently playing its exit transition.
  bool get isLeaving => switch (this) {
    EnteringPresence() || PresentPresence() => false,
    LeavingPresence() => true,
  };

  /// Whether the item is active in the live collection (entering or present).
  bool get isActive => switch (this) {
    EnteringPresence() || PresentPresence() => true,
    LeavingPresence() => false,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other.runtimeType == runtimeType;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// The item has been added and is running its enter transition.
final class EnteringPresence extends PresenceItemState {
  /// Creates an [EnteringPresence] state.
  const EnteringPresence();
}

/// The item is settled and active in the collection.
final class PresentPresence extends PresenceItemState {
  /// Creates a [PresentPresence] state.
  const PresentPresence();
}

/// The item has been removed from the collection and is running its exit transition.
final class LeavingPresence extends PresenceItemState {
  /// Creates a [LeavingPresence] state.
  const LeavingPresence();
}

/// Timing and accessibility context passed to enter and exit callbacks for a presence item.
final class PresenceCue {
  /// The item's index in the list when the transition began.
  final int index;

  /// Stagger delay in milliseconds for this item within its batch.
  final double stagger;

  /// Whether reduced motion is active for this transition.
  final bool calm;

  /// Creates a [PresenceCue] for an item transition.
  const PresenceCue({
    required this.index,
    required this.stagger,
    required this.calm,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PresenceCue &&
          other.index == index &&
          other.stagger == stagger &&
          other.calm == calm;

  @override
  int get hashCode => Object.hash(index, stagger, calm);

  @override
  String toString() =>
      'PresenceCue(index: $index, stagger: $stagger, calm: $calm)';
}

/// Extracts a stable identity key for [item] within a presence collection.
typedef PresenceKeyOf<T> = Object Function(T item);

/// Returns the starting rest [Pose] for an entering item given its [cue].
typedef PresencePoseBuilder = Pose Function(PresenceCue cue);

/// Drives an enter or exit motion on [element] using [cue].
typedef PresenceMoveRunner = void Function(
  GerakElement<Object?> element,
  PresenceCue cue,
);

/// Builds the widget for [item].
///
/// [GerakPresence] and `SliverGerakPresence` already wrap the returned widget in a [Moved] bound
/// to [node]; do not wrap it in a second [Moved] for the same [node].
typedef PresenceItemBuilder<T> = Widget Function(
  BuildContext context,
  T item,
  GerakNode node,
);

/// Arranges the live [children] of a [GerakPresence] widget (for example a [Column], [Row], or
/// [Wrap]).
typedef PresenceLayoutBuilder = Widget Function(List<Widget> children);

/// Default rest pose for an entering presence item. Not exported.
Pose defaultPresenceEnterRest(PresenceCue cue) =>
    cue.calm ? const {'opacity': 0} : const {'y': 16, 'opacity': 0};

/// Default enter move runner for a presence item. Not exported.
void runDefaultPresenceEnter(
  Engine<Object?> engine,
  GerakElement<Object?> element,
  PresenceCue cue,
) {
  final at = !cue.calm && cue.stagger > 0
      ? engine.time().current + cue.stagger
      : null;
  element.run(
    easeTo,
    EaseToParams(to: const {'y': 0, 'opacity': 1}, ms: cue.calm ? 1 : 220),
    at: at,
  );
}

/// Default exit move runner for a presence item. Not exported.
void runDefaultPresenceExit(GerakElement<Object?> element, PresenceCue cue) {
  element.removeWith(
    easeTo,
    EaseToParams(to: const {'opacity': 0}, ms: cue.calm ? 1 : 200),
  );
}

/// Formats a node name for an item identified by [itemKey]. Not exported.
String presenceNodeName(String prefix, Object itemKey) =>
    prefix.isEmpty ? '$itemKey' : '$prefix $itemKey';

/// Animates items entering, reordering, and leaving an arbitrary [layout] on [engine].
///
/// When an item is removed from [items], it is measured in place and hoisted out of [layout] into
/// an overlaid [Stack] slot wrapped in [ExcludeSemantics] and [IgnorePointer]. Surviving siblings
/// immediately reclaim its layout space and glide via [relayout] on the very first frame of the
/// exit, while the leaving item finishes its [exit] animation and disposes its [GerakNode].
///
/// For lazy scrollable lists inside a [CustomScrollView], use `SliverGerakPresence` instead.
class GerakPresence<T> extends StatefulWidget {
  /// The engine that drives item motions. When omitted, reads from the nearest [GerakStageScope].
  final Engine<Object?>? engine;

  /// The ordered items currently present in the collection.
  final List<T> items;

  /// Returns a stable key identifying each item across updates.
  final PresenceKeyOf<T> itemKey;

  /// Optional starting pose for entering items.
  ///
  /// Defaults to `{'opacity': 0}` when [PresenceCue.calm] is true, and `{'y': 16, 'opacity': 0}`
  /// otherwise.
  final PresencePoseBuilder? enterRest;

  /// Optional callback that runs an entering item's motion.
  ///
  /// Defaults to easing to `{'y': 0, 'opacity': 1}` over `220 ms` (or `1 ms` when calm).
  final PresenceMoveRunner? enter;

  /// Optional callback that runs a leaving item's exit motion (typically via
  /// `element.removeWith`).
  ///
  /// Defaults to removing with an ease to `{'opacity': 0}` over `200 ms` (or `1 ms` when calm).
  final PresenceMoveRunner? exit;

  /// Whether surviving items smoothly glide via [relayout] when [items] changes.
  final bool relayout;

  /// Optional spring token passed to [relayout] for surviving siblings.
  final SpringOptions? relayoutSpring;

  /// Delay step in milliseconds applied across items entering in the same batch.
  final double staggerMs;

  /// Whether items present on the initial mount run their [enter] transition.
  final bool animateInitial;

  /// Overrides reduced motion. When null, follows [engine]'s [MotionPolicy].
  final bool? reduced;

  /// Prefix used when naming each item's [GerakNode] for diagnostics and scene checks.
  final String name;

  /// Forwarded to each item's [Moved.selfFade] so callers can fade items themselves (for example
  /// with [AsPicture]) without an offscreen opacity layer.
  final bool selfFade;

  /// Builds the widget for each live item.
  final PresenceItemBuilder<T> builder;

  /// Optional builder used while an item is leaving. Defaults to [builder].
  final PresenceItemBuilder<T>? leavingBuilder;

  /// Arranges the live item widgets (for example `Column`, `Row`, or `Wrap`).
  final PresenceLayoutBuilder layout;

  /// Creates a [GerakPresence] widget for [items] laid out by [layout].
  const GerakPresence({
    super.key,
    this.engine,
    required this.items,
    required this.itemKey,
    this.enterRest,
    this.enter,
    this.exit,
    this.relayout = true,
    this.relayoutSpring,
    this.staggerMs = 0,
    this.animateInitial = false,
    this.reduced,
    this.name = 'presence',
    this.selfFade = false,
    required this.builder,
    this.leavingBuilder,
    required this.layout,
  }) : assert(staggerMs >= 0);

  @override
  State<GerakPresence<T>> createState() => _GerakPresenceState<T>();
}

final class _PresenceEntry<T> {
  final Object itemKey;
  T item;
  final GerakNode node;
  final GerakElement<Object?> element;
  final GlobalKey measureKey;
  final ValueKey<int> subtreeKey;
  PresenceItemState state;

  _PresenceEntry({
    required this.itemKey,
    required this.item,
    required this.node,
    required this.element,
    required this.measureKey,
    required this.subtreeKey,
    required this.state,
  });
}

final class _LeavingEntry<T> {
  final Object itemKey;
  final T item;
  final GerakNode node;
  final GerakElement<Object?> element;
  final GlobalKey measureKey;
  final ValueKey<int> subtreeKey;
  final Rect rect;
  final PresenceItemState state;

  const _LeavingEntry({
    required this.itemKey,
    required this.item,
    required this.node,
    required this.element,
    required this.measureKey,
    required this.subtreeKey,
    required this.rect,
  }) : state = const LeavingPresence();
}

class _GerakPresenceState<T> extends State<GerakPresence<T>> {
  static const Pose _atRest = {'opacity': 1};

  late final Engine<Object?> _engine;
  bool _initialized = false;
  bool _closing = false;
  bool _updating = false;
  int _nextId = 0;

  final GlobalKey _stackKey = GlobalKey();
  List<_PresenceEntry<T>> _live = [];
  final List<_LeavingEntry<T>> _leaving = [];

  bool get _reduced => widget.reduced ?? _engine.policy.isReduced;

  Pose _enterRest(PresenceCue cue) =>
      (widget.enterRest ?? defaultPresenceEnterRest)(cue);

  void _runEnter(GerakElement<Object?> element, PresenceCue cue) {
    final custom = widget.enter;
    if (custom != null) {
      custom(element, cue);
      return;
    }
    runDefaultPresenceEnter(_engine, element, cue);
  }

  void _runExit(GerakElement<Object?> element, PresenceCue cue) {
    final custom = widget.exit;
    if (custom != null) {
      custom(element, cue);
      return;
    }
    runDefaultPresenceExit(element, cue);
  }

  void _onNodeRemoved(GerakNode removedNode) {
    removedNode.dispose();
    if (_closing || !mounted) return;
    final before = _leaving.length;
    _leaving.removeWhere((entry) => identical(entry.node, removedNode));
    if (_leaving.length != before && !_updating) {
      setState(() {});
    }
  }

  _PresenceEntry<T> _createLiveEntry({
    required Object itemKey,
    required T item,
    required Pose rest,
    required PresenceItemState state,
  }) {
    final node = GerakNode(
      name: presenceNodeName(widget.name, itemKey),
      rest: rest,
      onRemoved: _onNodeRemoved,
    );
    final element = _engine.element(node, rest);
    return _PresenceEntry<T>(
      itemKey: itemKey,
      item: item,
      node: node,
      element: element,
      measureKey: GlobalKey(),
      subtreeKey: ValueKey<int>(_nextId++),
      state: state,
    );
  }

  Rect? _measureRect(GlobalKey measureKey) {
    final stackRender = _stackKey.currentContext?.findRenderObject();
    final itemRender = measureKey.currentContext?.findRenderObject();
    if (stackRender is! RenderBox ||
        !stackRender.attached ||
        !stackRender.hasSize) {
      return null;
    }
    if (itemRender is! RenderBox ||
        !itemRender.attached ||
        !itemRender.hasSize) {
      return null;
    }
    final topLeft = stackRender.globalToLocal(
      itemRender.localToGlobal(Offset.zero),
    );
    return topLeft & itemRender.size;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _engine = widget.engine ?? GerakStageScope.of(context).engine;
    final reduced = _reduced;
    final seen = <Object>{};
    final initial = <_PresenceEntry<T>>[];
    for (var i = 0; i < widget.items.length; i += 1) {
      final item = widget.items[i];
      final key = widget.itemKey(item);
      final unique = seen.add(key);
      assert(unique, 'GerakPresence: duplicate itemKey $key in items.');
      if (widget.animateInitial) {
        final cue = PresenceCue(
          index: i,
          stagger: i * widget.staggerMs,
          calm: reduced,
        );
        final entry = _createLiveEntry(
          itemKey: key,
          item: item,
          rest: _enterRest(cue),
          state: const EnteringPresence(),
        );
        _runEnter(entry.element, cue);
        initial.add(entry);
      } else {
        initial.add(
          _createLiveEntry(
            itemKey: key,
            item: item,
            rest: _atRest,
            state: const PresentPresence(),
          ),
        );
      }
    }
    _live = initial;
    _initialized = true;
  }

  @override
  void didUpdateWidget(GerakPresence<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_initialized) return;

    _updating = true;
    try {
      final reduced = _reduced;
      final previousByKey = <Object, _PresenceEntry<T>>{
        for (final entry in _live) entry.itemKey: entry,
      };
      final incomingKeys = <Object>{};
      for (final item in widget.items) {
        final key = widget.itemKey(item);
        final unique = incomingKeys.add(key);
        assert(unique, 'GerakPresence: duplicate itemKey $key in items.');
      }

      var listChanged = widget.items.length != _live.length;
      if (!listChanged) {
        for (var i = 0; i < widget.items.length; i += 1) {
          if (widget.itemKey(widget.items[i]) != _live[i].itemKey) {
            listChanged = true;
            break;
          }
        }
      }

      // 1. Measure & hoist leaving items out of layout before layout changes.
      var leaveBatchIndex = 0;
      for (var i = 0; i < _live.length; i += 1) {
        final entry = _live[i];
        if (incomingKeys.contains(entry.itemKey)) continue;
        final rect = _measureRect(entry.measureKey);
        entry.state = const LeavingPresence();
        if (rect == null) {
          entry.element.remove(now: true);
          continue;
        }
        final cue = PresenceCue(
          index: i,
          stagger: leaveBatchIndex * widget.staggerMs,
          calm: reduced,
        );
        leaveBatchIndex += 1;
        _leaving.add(
          _LeavingEntry<T>(
            itemKey: entry.itemKey,
            item: entry.item,
            node: entry.node,
            element: entry.element,
            measureKey: entry.measureKey,
            subtreeKey: entry.subtreeKey,
            rect: rect,
          ),
        );
        _runExit(entry.element, cue);
      }

      // 2. Capture surviving siblings' current layout boxes immediately so they
      //    glide on the very first frame of the update.
      if (listChanged && widget.relayout) {
        final surviving = <GerakElement<Object?>>[
          for (final entry in _live)
            if (incomingKeys.contains(entry.itemKey)) entry.element,
        ];
        if (surviving.isNotEmpty) {
          if (!reduced) {
            relayout(surviving, () {}, spring: widget.relayoutSpring);
          } else {
            for (final element in surviving) {
              element.cut();
            }
          }
        }
      }

      // 3. Reconcile surviving, re-entering, and newly entering items.
      final nextLive = <_PresenceEntry<T>>[];
      var enterBatchIndex = 0;
      for (var i = 0; i < widget.items.length; i += 1) {
        final item = widget.items[i];
        final key = widget.itemKey(item);
        final existing = previousByKey[key];
        if (existing != null) {
          existing.item = item;
          existing.state = switch (existing.state) {
            EnteringPresence() || PresentPresence() => const PresentPresence(),
            LeavingPresence() => const PresentPresence(),
          };
          nextLive.add(existing);
          continue;
        }

        final cue = PresenceCue(
          index: i,
          stagger: enterBatchIndex * widget.staggerMs,
          calm: reduced,
        );
        enterBatchIndex += 1;

        Pose? reenterPose;
        final cancelled = <_LeavingEntry<T>>[];
        _leaving.removeWhere((leaving) {
          if (leaving.itemKey != key) return false;
          cancelled.add(leaving);
          return true;
        });
        for (final leaving in cancelled) {
          reenterPose = Pose.of(leaving.node.pose);
          leaving.element.remove(now: true);
        }

        final rest = reenterPose != null && reenterPose.isNotEmpty
            ? reenterPose
            : _enterRest(cue);
        final entry = _createLiveEntry(
          itemKey: key,
          item: item,
          rest: rest,
          state: const EnteringPresence(),
        );
        _runEnter(entry.element, cue);
        nextLive.add(entry);
      }
      _live = nextLive;
    } finally {
      _updating = false;
    }
  }

  @override
  void dispose() {
    _closing = true;
    for (final entry in [..._live]) {
      entry.element.remove(now: true);
    }
    for (final leaving in [..._leaving]) {
      leaving.element.remove(now: true);
    }
    super.dispose();
  }

  Widget _buildLeaving(_LeavingEntry<T> leaving, BuildContext context) {
    final leavingBuilder = widget.leavingBuilder ?? widget.builder;
    final excluded = switch (leaving.state) {
      EnteringPresence() || PresentPresence() => false,
      LeavingPresence() => true,
    };
    return Positioned.fromRect(
      key: leaving.subtreeKey,
      rect: leaving.rect,
      child: ExcludeSemantics(
        excluding: excluded,
        child: IgnorePointer(
          ignoring: excluded,
          child: Moved(
            key: leaving.measureKey,
            node: leaving.node,
            selfFade: widget.selfFade,
            child: leavingBuilder(context, leaving.item, leaving.node),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final liveChildren = <Widget>[
      for (final entry in _live)
        Moved(
          key: entry.measureKey,
          node: entry.node,
          selfFade: widget.selfFade,
          child: widget.builder(context, entry.item, entry.node),
        ),
    ];

    return Stack(
      key: _stackKey,
      clipBehavior: Clip.none,
      children: [
        widget.layout(liveChildren),
        for (final leaving in _leaving) _buildLeaving(leaving, context),
      ],
    );
  }
}
