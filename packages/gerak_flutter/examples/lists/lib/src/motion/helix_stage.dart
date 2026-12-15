import 'package:flutter/foundation.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/helix_geometry.dart';
import '../domain/lists_effect.dart';
import 'lists_motion.dart';
import 'stoppable_clock.dart';

/// One card on the helix: the item index it shows, the node its widget reads, and its element.
final class HelixCard {
  final int index;
  final GerakNode node;
  final GerakElement<Object> element;

  const HelixCard(this.index, this.node, this.element);
}

/// A card's place on the helix: which item it is and the helix's shape.
final class HelixSlot {
  final int index;
  final HelixGeometry geometry;

  const HelixSlot(this.index, this.geometry);
}

/// Puts a card on the helix by the spin it is driven by: `t` is the spin, in items.
final onHelix = Move<HelixSlot>(
  (t, start, slot, world) => slot.geometry.poseAt(slot.index - t),
  name: 'onHelix',
);

/// The helix turned by native scrolling. A real scroll view takes the drags, flings, wheel and
/// keyboard, with its own physics, and its offset becomes the spin: a gerak value each card's run is
/// driven by. Like `ListView.builder`, only the cards near the front exist.
final class HelixStage extends ChangeNotifier implements ListsMotion {
  final HelixGeometry geometry;
  final StoppableClock _clock;
  final WidgetWriter _writer = WidgetWriter();
  late final Engine<Object> _engine;
  late final Value _spin;
  final Map<int, HelixCard> _cards = {};
  int _count;

  HelixStage({
    required Clock clock,
    required this.geometry,
    required this._count,
  }) : _clock = StoppableClock(clock) {
    _engine = createEngine(clock: _clock, writer: _writer);
    _spin = _engine.value(0);
    _sync();
  }

  /// How many items the helix holds.
  int get count => _count;

  /// The spin shown now, in items: 0 puts the first item at the front.
  double get spin => _spin.current;

  /// The cards that exist now, in index order.
  List<HelixCard> get cards => [
    for (final index in _cards.keys.toList()..sort()) _cards[index]!,
  ];

  /// The scroll view moved: [spin] items from the first.
  void scrollTo(double spin) {
    _spin.set(spin);
    _sync();
  }

  @override
  void play(ListsEffect effect, SendEvent send) {
    switch (effect) {
      case ItemAdded():
        _count++;
        _sync();
      case ItemRemoved():
        _count--;
        _sync();
      case Unchanged() || SectionShown() || ItemLeaving() || ItemsReordered():
        return;
    }
  }

  /// Makes the cards within reach of the spin and removes the rest.
  void _sync() {
    final window = geometry.shownAround(_spin.current, _count).toSet();
    final gone = _cards.keys.where((index) => !window.contains(index)).toList();
    final made = window.where((index) => !_cards.containsKey(index)).toList();
    if (gone.isEmpty && made.isEmpty) return;
    for (final index in gone) {
      _cards.remove(index)!.element.remove();
    }
    for (final index in made) {
      final node = GerakNode(name: 'helix $index');
      final element = _engine.element(
        node,
        geometry.poseAt(index - _spin.current),
      )..run(onHelix, HelixSlot(index, geometry), time: _spin);
      _cards[index] = HelixCard(index, node, element);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _clock.stop();
    _writer.dispose();
    super.dispose();
  }
}
