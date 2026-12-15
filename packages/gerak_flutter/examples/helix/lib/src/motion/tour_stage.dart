import 'package:flutter/foundation.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/helix_effect.dart';
import '../domain/helix_geometry.dart';
import 'helix_card.dart';
import 'helix_motion.dart';

/// The tour: a timeline that turns the whole helix once about its axis, from the card the user
/// left at the front, and loops without a seam since a full turn ends where it began. While a tour
/// runs, [timeline] is there for the scrubber and [cards] for the scene.
final class TourStage extends ChangeNotifier implements HelixMotion {
  final Clock clock;
  final HelixGeometry geometry;
  final int count;

  /// One full turn, in ms.
  final double ms;

  Timeline? _timeline;
  List<HelixCard> _cards = const [];

  TourStage({
    required this.clock,
    required this.geometry,
    required this.count,
    this.ms = 9000,
  });

  Timeline? get timeline => _timeline;
  List<HelixCard> get cards => _cards;

  @override
  void play(HelixEffect effect) {
    switch (effect) {
      case TourStarted(:final from):
        _start(from);
      case TourEnded():
        _stop();
      case Unchanged() || SpinTo() || Picked():
        return;
    }
  }

  void _start(int from) {
    _stop();
    final nodes = {
      for (final index in geometry.shownAround(from.toDouble(), count))
        index: GerakNode(name: 'tour card $index'),
    };
    final cards = <HelixCard>[];
    _timeline = createTimeline<Object>(
      clock: clock,
      writer: WidgetWriter(),
      ms: ms,
      loop: true,
      label: (node) => node is GerakNode ? node.name : '$node',
      build: (engine) {
        // Each build makes fresh elements on the same nodes; keep the newest for the scene.
        cards.clear();
        for (final MapEntry(key: index, value: node) in nodes.entries) {
          final slot = HelixSlot(index, geometry);
          final element = engine.element(
            node,
            geometry.poseAt((index - from).toDouble()),
          )..run(_turn, (slot: slot, from: from.toDouble(), ms: ms));
          cards.add(HelixCard(index, node, element));
        }
      },
    );
    _cards = List.unmodifiable(cards);
    _timeline!.play();
    notifyListeners();
  }

  void _stop() {
    final timeline = _timeline;
    if (timeline == null) return;
    timeline.dispose();
    _timeline = null;
    _cards = const [];
    notifyListeners();
  }

  @override
  void dispose() {
    _timeline?.dispose();
    super.dispose();
  }
}

/// Turns a card about the helix's axis at an even pace, one full turn over `ms`.
final _turn = Move<({HelixSlot slot, double from, double ms})>(
  (t, start, p, world) => p.slot.geometry.poseAt(
    p.slot.index - p.from,
    phase: 360 * (t.clamp(0, p.ms) / p.ms),
  ),
  name: 'tourTurn',
);
