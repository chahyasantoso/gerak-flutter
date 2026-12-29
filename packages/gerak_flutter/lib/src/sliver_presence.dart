import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart';

import 'clock.dart' show holdMidFrameDraws;
import 'presence.dart';
import 'stage.dart';
import 'widget.dart';

/// A lazy sliver list that animates items entering, reordering, and leaving inside a
/// [CustomScrollView].
///
/// Unlike [GerakPresence], which eagerly wraps an arbitrary [PresenceLayoutBuilder],
/// [SliverGerakPresence] returns a [SliverList.builder] directly and lazily instantiates each
/// item's [GerakNode] and engine element only when that item is built by the viewport.
///
/// Leaving items that are currently mounted stay in the sliver wrapped in [ExcludeSemantics] and
/// [IgnorePointer] until their [exit] animation finishes and triggers removal, at which point
/// surviving visible siblings smoothly glide via [relayout].
class SliverGerakPresence<T> extends StatefulWidget {
  /// The engine that drives item motions. When omitted, reads from the nearest [GerakStageScope].
  final Engine<Object?>? engine;

  /// The ordered items currently present in the sliver list.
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

  /// Whether surviving visible items smoothly glide via [relayout] when items shift.
  final bool relayout;

  /// Optional spring token passed to [relayout] for surviving siblings.
  final SpringOptions? relayoutSpring;

  /// Delay step in milliseconds applied across items entering in the same batch.
  final double staggerMs;

  /// Whether items present on the initial mount run their [enter] transition when built.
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

  /// Creates a lazy [SliverGerakPresence] widget for [items].
  const SliverGerakPresence({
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
    this.name = 'sliver presence',
    this.selfFade = false,
    required this.builder,
    this.leavingBuilder,
  }) : assert(staggerMs >= 0);

  @override
  State<SliverGerakPresence<T>> createState() => _SliverGerakPresenceState<T>();
}

final class _SliverEntry<T> {
  final Object itemKey;
  T item;
  final ValueKey<int> subtreeKey;
  PresenceItemState state;
  PresenceCue? pendingEnterCue;
  Pose? initialRestPose;
  GerakNode? node;
  GerakElement<Object?>? element;

  _SliverEntry({
    required this.itemKey,
    required this.item,
    required this.subtreeKey,
    required this.state,
    this.pendingEnterCue,
    this.initialRestPose,
  });
}

class _SliverGerakPresenceState<T> extends State<SliverGerakPresence<T>> {
  static const Pose _atRest = {'opacity': 1};

  late final Engine<Object?> _engine;
  bool _initialized = false;
  bool _closing = false;
  bool _updating = false;
  int _nextId = 0;

  List<_SliverEntry<T>> _entries = [];
  final Map<Key, int> _indexBySubtreeKey = {};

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

  void _rebuildKeyIndex() {
    _indexBySubtreeKey.clear();
    for (var i = 0; i < _entries.length; i += 1) {
      _indexBySubtreeKey[_entries[i].subtreeKey] = i;
    }
  }

  List<GerakElement<Object?>> _survivingMaterializedElements({
    int? excludingIndex,
  }) => <GerakElement<Object?>>[
    for (var i = 0; i < _entries.length; i += 1)
      if (i != excludingIndex &&
          _entries[i].state.isActive &&
          _entries[i].element != null)
        _entries[i].element!,
  ];

  void _onNodeRemoved(GerakNode removedNode) {
    removedNode.dispose();
    if (_closing || !mounted) return;
    final index = _entries.indexWhere(
      (entry) => identical(entry.node, removedNode),
    );
    if (index < 0) return;
    if (_updating) {
      _entries.removeAt(index);
      _rebuildKeyIndex();
      return;
    }
    final surviving = _survivingMaterializedElements(excludingIndex: index);
    void removeEntry() {
      setState(() {
        final current = _entries.indexWhere(
          (entry) => identical(entry.node, removedNode),
        );
        if (current >= 0) {
          _entries.removeAt(current);
          _rebuildKeyIndex();
        }
      });
    }

    if (widget.relayout && surviving.isNotEmpty) {
      if (!_reduced) {
        relayout(surviving, removeEntry, spring: widget.relayoutSpring);
      } else {
        for (final element in surviving) {
          element.cut();
        }
        removeEntry();
      }
    } else {
      removeEntry();
    }
  }

  GerakNode _materialize(_SliverEntry<T> entry) {
    final existing = entry.node;
    if (existing != null) return existing;

    return holdMidFrameDraws(() {
      final cue = entry.pendingEnterCue;
      entry.pendingEnterCue = null;
      final overrideRest = entry.initialRestPose;
      entry.initialRestPose = null;

      final rest = overrideRest != null && overrideRest.isNotEmpty
          ? overrideRest
          : cue != null
          ? _enterRest(cue)
          : _atRest;

      final node = GerakNode(
        name: presenceNodeName(widget.name, entry.itemKey),
        rest: rest,
        onRemoved: _onNodeRemoved,
      );
      final element = _engine.element(node, rest);
      entry
        ..node = node
        ..element = element;
      if (cue != null) {
        _runEnter(element, cue);
      }
      return node;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _engine = widget.engine ?? GerakStageScope.of(context).engine;
    final reduced = _reduced;
    final seen = <Object>{};
    final initial = <_SliverEntry<T>>[];
    for (var i = 0; i < widget.items.length; i += 1) {
      final item = widget.items[i];
      final key = widget.itemKey(item);
      final unique = seen.add(key);
      assert(unique, 'SliverGerakPresence: duplicate itemKey $key in items.');
      if (widget.animateInitial) {
        initial.add(
          _SliverEntry<T>(
            itemKey: key,
            item: item,
            subtreeKey: ValueKey<int>(_nextId++),
            state: const EnteringPresence(),
            pendingEnterCue: PresenceCue(
              index: i,
              stagger: i * widget.staggerMs,
              calm: reduced,
            ),
          ),
        );
      } else {
        initial.add(
          _SliverEntry<T>(
            itemKey: key,
            item: item,
            subtreeKey: ValueKey<int>(_nextId++),
            state: const PresentPresence(),
          ),
        );
      }
    }
    _entries = initial;
    _rebuildKeyIndex();
    _initialized = true;
  }

  @override
  void didUpdateWidget(SliverGerakPresence<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_initialized) return;

    _updating = true;
    try {
      final reduced = _reduced;
      final incomingKeys = <Object>{};
      for (final item in widget.items) {
        final key = widget.itemKey(item);
        final unique = incomingKeys.add(key);
        assert(unique, 'SliverGerakPresence: duplicate itemKey $key in items.');
      }

      final previousLive = <_SliverEntry<T>>[
        for (final entry in _entries)
          if (entry.state.isActive) entry,
      ];
      var liveOrderChanged = widget.items.length != previousLive.length;
      if (!liveOrderChanged) {
        for (var i = 0; i < widget.items.length; i += 1) {
          if (widget.itemKey(widget.items[i]) != previousLive[i].itemKey) {
            liveOrderChanged = true;
            break;
          }
        }
      }

      // 1. Walk prior entries to classify surviving, leaving, and cancelled
      //    re-entering entries while preserving relative display positions.
      final survivingByKey = <Object, _SliverEntry<T>>{};
      final reenterPoseByKey = <Object, Pose>{};
      final leavingAtHead = <_SliverEntry<T>>[];
      final leavingAfterKey = <Object, List<_SliverEntry<T>>>{};
      Object? lastSurvivingKey;
      var leaveBatchIndex = 0;
      var oldLiveIndex = 0;

      for (final entry in _entries) {
        final key = entry.itemKey;
        switch (entry.state) {
          case LeavingPresence():
            if (incomingKeys.contains(key)) {
              final node = entry.node;
              if (node != null && node.pose.isNotEmpty) {
                reenterPoseByKey[key] = Pose.of(node.pose);
              }
              entry.element?.remove(now: true);
            } else if (lastSurvivingKey == null) {
              leavingAtHead.add(entry);
            } else {
              (leavingAfterKey[lastSurvivingKey] ??= []).add(entry);
            }
          case EnteringPresence() || PresentPresence():
            final currentLiveIndex = oldLiveIndex;
            oldLiveIndex += 1;
            if (incomingKeys.contains(key)) {
              survivingByKey[key] = entry;
              lastSurvivingKey = key;
            } else {
              final element = entry.element;
              final node = entry.node;
              final isOnscreen =
                  element != null && node != null && place(node) != null;
              if (isOnscreen) {
                entry.state = const LeavingPresence();
                final cue = PresenceCue(
                  index: currentLiveIndex,
                  stagger: leaveBatchIndex * widget.staggerMs,
                  calm: reduced,
                );
                leaveBatchIndex += 1;
                _runExit(element, cue);
                if (lastSurvivingKey == null) {
                  leavingAtHead.add(entry);
                } else {
                  (leavingAfterKey[lastSurvivingKey] ??= []).add(entry);
                }
              } else {
                element?.remove(now: true);
              }
            }
        }
      }

      // 2. Glide surviving visible siblings if the live list reordered/grew.
      if (liveOrderChanged && widget.relayout) {
        final surviving = <GerakElement<Object?>>[
          for (final entry in survivingByKey.values)
            if (entry.element != null) entry.element!,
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

      // 3. Assemble the combined display sequence preserving leaving slots.
      final nextEntries = <_SliverEntry<T>>[...leavingAtHead];
      var enterBatchIndex = 0;
      for (var i = 0; i < widget.items.length; i += 1) {
        final item = widget.items[i];
        final key = widget.itemKey(item);
        final surviving = survivingByKey[key];
        if (surviving != null) {
          surviving
            ..item = item
            ..state = const PresentPresence();
          nextEntries.add(surviving);
        } else {
          final cue = PresenceCue(
            index: i,
            stagger: enterBatchIndex * widget.staggerMs,
            calm: reduced,
          );
          enterBatchIndex += 1;
          nextEntries.add(
            _SliverEntry<T>(
              itemKey: key,
              item: item,
              subtreeKey: ValueKey<int>(_nextId++),
              state: const EnteringPresence(),
              pendingEnterCue: cue,
              initialRestPose: reenterPoseByKey[key],
            ),
          );
        }
        final anchoredLeaving = leavingAfterKey.remove(key);
        if (anchoredLeaving != null) {
          nextEntries.addAll(anchoredLeaving);
        }
      }
      for (final remaining in leavingAfterKey.values) {
        nextEntries.addAll(remaining);
      }

      _entries = nextEntries;
      _rebuildKeyIndex();
    } finally {
      _updating = false;
    }
  }

  @override
  void dispose() {
    _closing = true;
    for (final entry in [..._entries]) {
      entry.element?.remove(now: true);
    }
    super.dispose();
  }

  Widget _buildItem(BuildContext context, int index) {
    final entry = _entries[index];
    final node = _materialize(entry);
    final isLeaving = switch (entry.state) {
      EnteringPresence() || PresentPresence() => false,
      LeavingPresence() => true,
    };
    final built = switch (entry.state) {
      EnteringPresence() ||
      PresentPresence() => widget.builder(context, entry.item, node),
      LeavingPresence() => (widget.leavingBuilder ?? widget.builder)(
        context,
        entry.item,
        node,
      ),
    };
    return KeyedSubtree(
      key: entry.subtreeKey,
      child: ExcludeSemantics(
        excluding: isLeaving,
        child: IgnorePointer(
          ignoring: isLeaving,
          child: Moved(node: node, selfFade: widget.selfFade, child: built),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SliverList.builder(
    itemCount: _entries.length,
    findChildIndexCallback: (key) => _indexBySubtreeKey[key],
    itemBuilder: _buildItem,
  );
}
