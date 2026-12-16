/// Origin for [stagger]: a named edge or center, or an item index.
sealed class StaggerFrom {
  const StaggerFrom();

  /// The first item starts first.
  static const start = _Edge.start;

  /// The last item starts first.
  static const end = _Edge.end;

  /// The middle item starts first, and the delay grows outwards.
  static const center = _Edge.center;

  /// From item [i].
  const factory StaggerFrom.index(double i) = _Index;
}

enum _EdgeKind { start, end, center }

final class _Edge extends StaggerFrom {
  final _EdgeKind kind;
  const _Edge._(this.kind);
  static const start = _Edge._(_EdgeKind.start);
  static const end = _Edge._(_EdgeKind.end);
  static const center = _Edge._(_EdgeKind.center);
}

final class _Index extends StaggerFrom {
  final double i;
  const _Index(this.i);
}

/// [each] times item [i]'s distance from [from] among [count] items.
double stagger(
  int i,
  int count, {
  required double each,
  StaggerFrom from = StaggerFrom.start,
}) {
  if (count < 1) {
    throw RangeError('stagger: count must be a whole number of at least 1.');
  }
  if (i < 0 || i >= count) {
    throw RangeError(
      'stagger: i must be a whole number from 0 to ${count - 1}.',
    );
  }
  if (!each.isFinite || each < 0) {
    throw RangeError('stagger: each must be a finite number at least 0.');
  }
  final double distance = switch (from) {
    _Index(:final i) when !i.isFinite => throw RangeError(
      'stagger: from must be a finite number.',
    ),
    _Index(i: final at) => (i - at).abs(),
    _Edge(kind: _EdgeKind.start) => i.toDouble(),
    _Edge(kind: _EdgeKind.end) => (count - 1 - i).toDouble(),
    _Edge(kind: _EdgeKind.center) => _center(i, count),
  };
  return each * distance;
}

double _center(int i, int count) {
  final low = (count - 1) ~/ 2;
  final high = ((count - 1) / 2).ceil();
  return (i < low ? low - i : (i > high ? i - high : 0)).toDouble();
}
