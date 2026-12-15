import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/helix_effect.dart';
import '../domain/helix_geometry.dart';
import 'helix_card.dart';
import 'helix_motion.dart';

/// The helix the user turns. One gerak value holds the spin the user asks for, and a smoothed copy
/// of it drives every card's run, so a drag, a fling or a tap all glide on one spring. Like a
/// `ListView.builder`, only the cards near the front exist: when the spin moves, cards coming into
/// [HelixGeometry.reach] are made and cards leaving it are removed, and [cards] tells the scene.
final class HelixStage extends ChangeNotifier implements HelixMotion {
  final HelixGeometry geometry;
  final int count;
  final WidgetWriter _writer = WidgetWriter();
  late final Engine<Object> _engine;
  late final Value _spin;
  late final Signal _smooth;
  late final void Function() _unwatch;
  final Map<int, HelixCard> _cards = {};
  Set<int> _window = {};
  bool _syncQueued = false;
  bool _disposed = false;

  HelixStage({
    required Clock clock,
    required this.geometry,
    required this.count,
    double start = 0,
  }) {
    _engine = createEngine(clock: clock, writer: _writer);
    _spin = _engine.value(start);
    _smooth = _engine.smooth(_spin, stiffness: 210, damping: 28);
    _sync();
    _unwatch = _engine.watch(_smooth, (_) => _queueSync());
  }

  /// The cards that exist now, by item index, in index order.
  List<HelixCard> get cards => [
    for (final index in _cards.keys.toList()..sort()) _cards[index]!,
  ];

  /// The spin the cards show now, in items.
  double get spin => _smooth.current;

  @override
  void play(HelixEffect effect) {
    switch (effect) {
      case Unchanged() || TourStarted():
        return;
      case SpinTo(:final target):
        _turnTo(target);
      case Picked(:final index):
        _turnTo(index.toDouble());
        _cards[index]?.element.run(
          kick,
          const KickParams(speed: {'rotate': 260}),
          lane: 'pop',
        );
      case TourEnded(:final resume):
        _turnTo(resume);
    }
  }

  void _turnTo(double target) {
    _spin.set(target);
    // Make the cards on the way now, so a fast turn never shows a gap.
    _sync();
  }

  /// A watch may not change the engine, so the window is brought up to date just after the tick.
  void _queueSync() {
    if (_syncQueued) return;
    _syncQueued = true;
    scheduleMicrotask(() {
      _syncQueued = false;
      if (!_disposed) _sync();
    });
  }

  /// Makes the cards shown anywhere between where the spin is and where it heads, and removes the
  /// rest.
  void _sync() {
    final now = _smooth.current;
    final low = math.min(now, _spin.current);
    final high = math.max(now, _spin.current);
    final window = {
      ...geometry.shownAround(low, count),
      ...geometry.shownAround(high, count),
      for (
        var i = math.max(0, low.ceil());
        i <= math.min(count - 1, high.floor());
        i++
      )
        i,
    };
    if (setEquals(window, _window)) return;
    for (final index in _window.difference(window)) {
      _cards.remove(index)?.element.remove();
    }
    for (final index in window.difference(_window)) {
      _cards[index] = _make(index, now);
    }
    _window = window;
    notifyListeners();
  }

  HelixCard _make(int index, double now) {
    final node = GerakNode(name: 'card $index');
    final element = _engine.element(node, geometry.poseAt(index - now))
      ..lane('pop', mode: LaneMode.add)
      ..run(onHelix, HelixSlot(index, geometry), time: _smooth);
    return HelixCard(index, node, element);
  }

  @override
  void dispose() {
    _disposed = true;
    _unwatch();
    _writer.dispose();
    super.dispose();
  }
}
