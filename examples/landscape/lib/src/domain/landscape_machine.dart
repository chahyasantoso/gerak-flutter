import 'dart:math' as math;

import 'package:gerak/moves.dart' show mix;

import 'landscape_effect.dart';
import 'landscape_event.dart';
import 'landscape_state.dart';
import 'stage_size.dart';

/// Rings closer together than this along a drag are skipped, so a drag leaves a trail, not a smear.
const double ringSpacing = 22;

/// The top strip of the lake where no ring starts, so rings never spill over the shore.
const double ringMargin = 14;

/// The next state and what to show, for [event] in [state]. Pure: no clock, no engine.
(LandscapeState, List<LandscapeEffect>) transition(
  LandscapeState state,
  LandscapeEvent event,
) {
  if (state.reduced) return (state, const []);
  switch (event) {
    case PointerMoved(:final x, :final y):
      final parallax = Parallax(
        (x / stageWidth - 0.5) * 2,
        (y / stageHeight - 0.5) * 2,
      );
      if (!state.drawing) return (state, [parallax]);
      final (next, ring) = _ring(state, x, y);
      return (next, [parallax, ?ring]);
    case PointerPressed(:final x, :final y):
      if (y >= lakeTop) {
        final drawing = state.copyWith(drawing: true, lastRing: () => null);
        final (next, ring) = _ring(drawing, x, y);
        return (next, [?ring]);
      }
      return (state.copyWith(gusts: state.gusts + 1), const [Gust()]);
    case PointerReleased():
      return state.drawing
          ? (state.copyWith(drawing: false), const [])
          : (state, const []);
  }
}

/// A ring at the scene point [x], [y] if it is far enough into the lake and from the last ring.
(LandscapeState, Ring?) _ring(LandscapeState state, double x, double y) {
  final lakeY = y - lakeTop;
  if (lakeY < ringMargin) return (state, null);
  final last = state.lastRing;
  if (last != null &&
      math.sqrt(math.pow(x - last.x, 2) + math.pow(lakeY - last.y, 2)) <
          ringSpacing) {
    return (state, null);
  }
  final size = mix(0.55, 1.35, math.min(1, lakeY / lakeHeight));
  return (
    state.copyWith(lastRing: () => (x: x, y: lakeY), rings: state.rings + 1),
    Ring(x, lakeY, size),
  );
}
