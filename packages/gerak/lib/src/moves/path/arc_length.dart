import 'dart:math' as math;

const _samples = 32;

typedef _Sample = ({double length, int segment, double t});

/// The length of a curve made of segments, and the segment and local t at a distance along it.
final class ArcLength {
  final double total;
  final List<_Sample> _table;

  const ArcLength._(this.total, this._table);

  /// The segment and its local t at [distance] along the curve, clamped to its ends.
  ({int segment, double t}) locate(double distance) {
    final goal = math.max(0.0, math.min(total, distance));
    var low = 0;
    var high = _table.length - 1;
    while (high - low > 1) {
      final mid = (low + high) >> 1;
      if (_table[mid].length <= goal) {
        low = mid;
      } else {
        high = mid;
      }
    }
    final from = _table[low];
    final to = _table[high];
    final span = to.length - from.length;
    final fraction = span > 0 ? (goal - from.length) / span : 0.0;
    final fromT = from.segment == to.segment ? from.t : 0.0;
    return (segment: to.segment, t: fromT + (to.t - fromT) * fraction);
  }
}

double _distance(List<double> a, List<double> b) {
  var sum = 0.0;
  for (var i = 0; i < a.length; i++) {
    final d = b[i] - a[i];
    sum += d * d;
  }
  return math.sqrt(sum);
}

/// A sampled arc-length table over [segments] curves of any dimension, read back by distance.
ArcLength arcLength(
  int segments,
  List<double> Function(int segment, double t) pointAt,
) {
  final table = <_Sample>[(length: 0, segment: 0, t: 0)];
  var length = 0.0;
  for (var segment = 0; segment < segments; segment++) {
    var last = pointAt(segment, 0);
    for (var i = 1; i <= _samples; i++) {
      final t = i / _samples;
      final next = pointAt(segment, t);
      length += _distance(last, next);
      table.add((length: length, segment: segment, t: t));
      last = next;
    }
  }
  return ArcLength._(length, table);
}
