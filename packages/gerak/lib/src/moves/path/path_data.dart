import 'dart:math' as math;

/// One cubic Bézier segment from (x0, y0) to (x3, y3) with controls (x1, y1) and (x2, y2).
final class Cubic {
  /// The start point's x.
  final double x0;

  /// The start point's y.
  final double y0;

  /// The first control point's x.
  final double x1;

  /// The first control point's y.
  final double y1;

  /// The second control point's x.
  final double x2;

  /// The second control point's y.
  final double y2;

  /// The end point's x.
  final double x3;

  /// The end point's y.
  final double y3;

  const Cubic(
    this.x0,
    this.y0,
    this.x1,
    this.y1,
    this.x2,
    this.y2,
    this.x3,
    this.y3,
  );

  @override
  bool operator ==(Object other) =>
      other is Cubic &&
      other.x0 == x0 &&
      other.y0 == y0 &&
      other.x1 == x1 &&
      other.y1 == y1 &&
      other.x2 == x2 &&
      other.y2 == y2 &&
      other.x3 == x3 &&
      other.y3 == y3;

  @override
  int get hashCode => Object.hash(x0, y0, x1, y1, x2, y2, x3, y3);

  @override
  String toString() => 'Cubic($x0, $y0, $x1, $y1, $x2, $y2, $x3, $y3)';
}

/// The outlines of path data: each outline is the cubics of one subpath, plus [error] if malformed.
typedef PathRead = ({List<List<Cubic>> outlines, String? error});

const _arity = {
  'm': 2,
  'l': 2,
  'h': 1,
  'v': 1,
  'c': 6,
  's': 4,
  'q': 4,
  't': 2,
  'a': 7,
  'z': 0,
};

/// A straight line as a cubic.
Cubic _line(double x0, double y0, double x3, double y3) => Cubic(
  x0,
  y0,
  x0 + (x3 - x0) / 3,
  y0 + (y3 - y0) / 3,
  x0 + (x3 - x0) * 2 / 3,
  y0 + (y3 - y0) * 2 / 3,
  x3,
  y3,
);

/// A quadratic raised to the cubic that draws the same curve.
Cubic _raised(
  double x0,
  double y0,
  double qx,
  double qy,
  double x2,
  double y2,
) => Cubic(
  x0,
  y0,
  x0 + (qx - x0) * 2 / 3,
  y0 + (qy - y0) * 2 / 3,
  x2 + (qx - x2) * 2 / 3,
  y2 + (qy - y2) * 2 / 3,
  x2,
  y2,
);

double _sq(double v) => v * v;

/// An elliptical arc as cubics of at most a quarter turn each.
List<Cubic> _arc(
  double x0,
  double y0,
  double rxIn,
  double ryIn,
  double degrees,
  bool large,
  bool sweep,
  double x1,
  double y1,
) {
  if (x0 == x1 && y0 == y1) return const [];
  var rx = rxIn.abs();
  var ry = ryIn.abs();
  if (rx == 0 || ry == 0) return [_line(x0, y0, x1, y1)];
  final phi = degrees * math.pi / 180;
  final cos = math.cos(phi);
  final sin = math.sin(phi);
  final dx = (x0 - x1) / 2;
  final dy = (y0 - y1) / 2;
  final px = cos * dx + sin * dy;
  final py = -sin * dx + cos * dy;
  final grown = _sq(px / rx) + _sq(py / ry);
  if (grown > 1) {
    rx *= math.sqrt(grown);
    ry *= math.sqrt(grown);
  }
  final numerator = _sq(rx * ry) - _sq(rx * py) - _sq(ry * px);
  final denominator = _sq(rx * py) + _sq(ry * px);
  final factor =
      (large == sweep ? -1 : 1) *
      math.sqrt(math.max(0, numerator / denominator));
  final cxp = factor * rx * py / ry;
  final cyp = -factor * ry * px / rx;
  final cx = cos * cxp - sin * cyp + (x0 + x1) / 2;
  final cy = sin * cxp + cos * cyp + (y0 + y1) / 2;
  double angle(double ux, double uy, double vx, double vy) =>
      math.atan2(ux * vy - uy * vx, ux * vx + uy * vy);
  final start = angle(1, 0, (px - cxp) / rx, (py - cyp) / ry);
  var sweepBy = angle(
    (px - cxp) / rx,
    (py - cyp) / ry,
    (-px - cxp) / rx,
    (-py - cyp) / ry,
  );
  if (!sweep && sweepBy > 0) sweepBy -= 2 * math.pi;
  if (sweep && sweepBy < 0) sweepBy += 2 * math.pi;
  final count = math.max(1, (sweepBy.abs() / (math.pi / 2) - 1e-9).ceil());
  final step = sweepBy / count;
  final k = 4 / 3 * math.tan(step / 4);
  (double, double, double, double) at(double theta) {
    final c = math.cos(theta);
    final s = math.sin(theta);
    return (
      cx + rx * c * cos - ry * s * sin,
      cy + rx * c * sin + ry * s * cos,
      -rx * s * cos - ry * c * sin,
      -rx * s * sin + ry * c * cos,
    );
  }

  final out = <Cubic>[];
  var (ax, ay, adx, ady) = at(start);
  for (var index = 0; index < count; index++) {
    final (bx, by, bdx, bdy) = at(start + step * (index + 1));
    final last = index == count - 1;
    out.add(
      Cubic(
        index == 0 ? x0 : ax,
        index == 0 ? y0 : ay,
        ax + k * adx,
        ay + k * ady,
        bx - k * bdx,
        by - k * bdy,
        last ? x1 : bx,
        last ? y1 : by,
      ),
    );
    (ax, ay, adx, ady) = (bx, by, bdx, bdy);
  }
  return out;
}

final _space = RegExp(r'[\s,]');
final _letter = RegExp(r'[a-zA-Z]');
final _number = RegExp(r'[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?');

/// Reads numbers and arc flags from path data one token at a time.
final class _Scanner {
  final String text;
  int index = 0;
  _Scanner(this.text);

  void skip() {
    while (index < text.length && _space.hasMatch(text[index])) {
      index++;
    }
  }

  double? number() {
    skip();
    final match = _number.matchAsPrefix(text, index);
    if (match == null) return null;
    index = match.end;
    return double.parse(match[0]!);
  }

  bool? flag() {
    skip();
    if (index >= text.length) return null;
    final char = text[index];
    if (char != '0' && char != '1') return null;
    index++;
    return char == '1';
  }
}

/// The outlines of SVG path data in the path's own units: every command, absolute and relative,
/// with arcs and quadratics made cubic and each closing line explicit.
PathRead pathFrom(String data) {
  final scanner = _Scanner(data);
  final outlines = <List<Cubic>>[];
  var cubics = <Cubic>[];
  var x = 0.0;
  var y = 0.0;
  var startX = 0.0;
  var startY = 0.0;
  (double, double)? control;
  (double, double)? quadratic;
  var command = '';
  var started = false;
  void finish(bool closed) {
    if (cubics.isNotEmpty || closed) outlines.add(cubics);
    cubics = [];
  }

  PathRead fail(String why) {
    finish(false);
    return (outlines: outlines, error: why);
  }

  for (;;) {
    scanner.skip();
    if (scanner.index >= data.length) break;
    final char = data[scanner.index];
    if (_letter.hasMatch(char)) {
      if (!_arity.containsKey(char.toLowerCase())) {
        return fail('unknown command "$char"');
      }
      command = char;
      scanner.index++;
    } else if (command == '' || command.toLowerCase() == 'z') {
      return fail('numbers with no command to take them');
    }
    if (!started && command.toLowerCase() != 'm') {
      return fail('data does not start with a move');
    }
    final lower = command.toLowerCase();
    final relative = command != command.toUpperCase();
    if (lower == 'z') {
      if (cubics.isNotEmpty && (x != startX || y != startY)) {
        cubics.add(_line(x, y, startX, startY));
      }
      finish(true);
      x = startX;
      y = startY;
      control = null;
      quadratic = null;
      continue;
    }
    final values = <double>[];
    final arity = _arity[lower]!;
    for (var at = 0; at < arity; at++) {
      if (lower == 'a' && (at == 3 || at == 4)) {
        final flag = scanner.flag();
        if (flag == null) return fail('bad arc flag');
        values.add(flag ? 1 : 0);
      } else {
        final value = scanner.number();
        if (value == null) return fail('missing number for "$command"');
        values.add(value);
      }
    }
    double v(int i) => i < values.length ? values[i] : 0;
    final ox = relative ? x : 0.0;
    final oy = relative ? y : 0.0;
    switch (lower) {
      case 'm':
        finish(false);
        x = ox + v(0);
        y = oy + v(1);
        startX = x;
        startY = y;
        started = true;
        control = null;
        quadratic = null;
        command = relative ? 'l' : 'L';
      case 'l':
        final nx = ox + v(0);
        final ny = oy + v(1);
        cubics.add(_line(x, y, nx, ny));
        x = nx;
        y = ny;
        control = null;
        quadratic = null;
      case 'h':
        final nx = ox + v(0);
        cubics.add(_line(x, y, nx, y));
        x = nx;
        control = null;
        quadratic = null;
      case 'v':
        final ny = oy + v(0);
        cubics.add(_line(x, y, x, ny));
        y = ny;
        control = null;
        quadratic = null;
      case 'c':
        final cubic = Cubic(
          x,
          y,
          ox + v(0),
          oy + v(1),
          ox + v(2),
          oy + v(3),
          ox + v(4),
          oy + v(5),
        );
        cubics.add(cubic);
        control = (cubic.x2, cubic.y2);
        quadratic = null;
        x = cubic.x3;
        y = cubic.y3;
      case 's':
        final reflected = control;
        final (cx, cy) = reflected == null
            ? (x, y)
            : (2 * x - reflected.$1, 2 * y - reflected.$2);
        final cubic = Cubic(
          x,
          y,
          cx,
          cy,
          ox + v(0),
          oy + v(1),
          ox + v(2),
          oy + v(3),
        );
        cubics.add(cubic);
        control = (cubic.x2, cubic.y2);
        quadratic = null;
        x = cubic.x3;
        y = cubic.y3;
      case 'q':
        final qx = ox + v(0);
        final qy = oy + v(1);
        cubics.add(_raised(x, y, qx, qy, ox + v(2), oy + v(3)));
        quadratic = (qx, qy);
        control = null;
        x = ox + v(2);
        y = oy + v(3);
      case 't':
        final before = quadratic;
        final (qx, qy) = before == null
            ? (x, y)
            : (2 * x - before.$1, 2 * y - before.$2);
        cubics.add(_raised(x, y, qx, qy, ox + v(0), oy + v(1)));
        quadratic = (qx, qy);
        control = null;
        x = ox + v(0);
        y = oy + v(1);
      case 'a':
        final nx = ox + v(5);
        final ny = oy + v(6);
        cubics.addAll(
          _arc(x, y, v(0), v(1), v(2), v(3) == 1, v(4) == 1, nx, ny),
        );
        x = nx;
        y = ny;
        control = null;
        quadratic = null;
      default:
        return fail('unknown command "$command"');
    }
  }
  finish(false);
  return (outlines: outlines, error: null);
}
