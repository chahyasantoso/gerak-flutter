import 'dart:math' as math;

import '../../gerak.dart';

/// Global grid frame index at [time] ms for an [fps] grid.
int gridIndex(double time, double fps) => ((time * fps) / 1000 + 1e-6).floor();

/// A move snapped to a global grid of [fps] frames per second.
final class SteppedMove<P> extends Move<P> {
  /// The grid's frame rate.
  final double fps;

  SteppedMove._(
    super.fn,
    this.fps, {
    required super.name,
    super.timing,
    super.holds,
  });
}

/// The [fps] of a move wrapped with [stepped], or null.
double? gridOf(Move<Object?> move) => move is SteppedMove ? move.fps : null;

/// Asks [move] at `start.at + t` rounded down to a global grid of [fps] frames per second.
Move<P> stepped<P>(Move<P> move, {required double fps}) {
  if (!fps.isFinite || fps <= 0) {
    throw RangeError('stepped: fps must be a finite number above 0.');
  }
  return SteppedMove<P>._(
    (t, start, params, world) {
      final snapped = (gridIndex(start.at + t, fps) * 1000) / fps - start.at;
      return move(math.max(0, snapped), start, params, world);
    },
    fps,
    name: move.name,
    holds: move.holds,
    timing: (start, params) {
      final base = move.timing(start, params);
      if (base == null) return null;
      double align(double d) => d <= 0
          ? 0.0
          : math.max(
              0.0,
              (((start.at + d) * fps) / 1000 - 1e-6).ceil() * (1000 / fps) -
                  start.at,
            );
      return (lands: align(base.lands), settles: align(base.settles));
    },
  );
}
