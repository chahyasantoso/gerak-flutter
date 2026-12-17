import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

/// How long the sack's page takes to open and to close, in ms; with reduced motion, both.
const sackOpenMs = 560;
const sackCloseMs = 440;
const sackCalmMs = 220;

/// How much later each line of the sack springs in than the one above it, in ms, after the first
/// waits [lineFirstMs].
const lineStaggerMs = 55.0;
const lineFirstMs = 220.0;

/// How long a line takes to spring in, in ms.
const lineEnterMs = 460.0;

/// How long a line taken out flies before it is gone, in ms; with reduced motion, it fades.
const lineThrowMs = 520.0;
const lineFadeMs = 160.0;

/// A pose as a function of a value's number: the value drives the run, so its `t` is the number.
final _onValue = Move<Pose Function(double t)>(
  (t, _, at, _) => at(t),
  name: 'on value',
);

double _clamp(double t) => t < 0 ? 0 : (t > 1 ? 1 : t);

double _span(double t, double from, double to) =>
    _clamp((t - from) / (to - from));

double _smooth(double u) => u * u * (3 - 2 * u);

/// Overshoots a little past 1 and settles back, as a back-out ease does.
double _backOut(double u, [double over = 1.70158]) {
  final v = u - 1;
  return 1 + (over + 1) * v * v * v + over * v * v;
}

/// A line of the sack springs up into its place after [delay] ms, fading in, and overshoots it a
/// little. Before its turn it waits below, unseen.
final lineEnter = Move<double>((t, _, delay, _) {
  if (t >= delay + lineEnterMs + 1) return null;
  final u = _clamp((t - delay) / lineEnterMs);
  return {
    'y': 36 * (1 - _backOut(u, 1.2)),
    'opacity': _smooth(_clamp((t - delay) / 180)),
  };
}, name: 'line enter');

/// A line taken out with reduced motion: it fades where it is, an exit for `removeWith`.
final lineFade = Move<double>((t, start, ms, _) {
  if (t >= ms + 1) return null;
  return {'opacity': (start.pose['opacity'] ?? 1) * (1 - _clamp(t / ms))};
}, name: 'line fade');

/// With reduced motion, a line that moved up into a place taken out: unseen for its first two
/// frames, as the list lays out without the line, then fading in where it now is.
final lineShow = Move<double>((t, _, ms, _) {
  if (t >= ms + 35) return null;
  return {'opacity': _clamp((t - 34) / ms)};
}, name: 'line show');

/// The throw a line taken out leaves with: off to the right and up, turning, falling and fading.
const lineThrow = ThrowOutParams(
  vx: 760,
  vy: -380,
  ms: lineThrowMs,
  spin: 140,
  gravity: 2200,
);

/// The sack's page's motion, on its route's number: 0 with the page shut, 1 with it open, and
/// every number between as the route plays, is swiped back by hand, or reverses. Each pose is a
/// function of that number alone, as on the product page.
///
/// The nodes:
/// - `sack scrim`: over the page below it, which dims.
/// - `sack sheet`: the page's sheet, which rises.
/// - `sack back`: the back button.
/// - `sack header`: the big sack in the header. It grows out of the sack button that was tapped:
///   it starts where that button is, at its size, and arcs up into the header.
/// - `sack title`: the header's words.
///
/// The inputs:
/// - `route(t)`: the route's number.
/// - `open(drop, dx, dy, from)`: the page opens; the sheet starts `drop` px below its place,
///   and the header's sack `dx`, `dy` px from its own, at `from` of its size.
MotionInputs sackWith<N>(MotionScene<N> scene, {bool calm = false}) {
  final engine = scene.engine;
  final route = engine.value(0);
  var drop = 900.0;
  var dx = 0.0, dy = 0.0, from = 1.0;

  Element<N> on(String name, [Pose rest = const {}]) =>
      engine.element(scene.node(name), rest);

  final scrim = on('sack scrim');
  final sheet = on('sack sheet');
  final back = on('sack back');
  final header = on('sack header');
  final title = on('sack title');

  void run(Element<N> element, Pose Function(double t) at, {String? lane}) =>
      element.run(_onValue, at, lane: lane, time: route);

  run(scrim, (double t) => {'opacity': _smooth(_span(t, 0, 0.7))});
  if (calm) {
    run(sheet, (double t) => {'opacity': t});
    run(back, (double t) => {'opacity': t});
    run(header, (double t) => {'opacity': t});
    run(title, (double t) => {'opacity': t});
  } else {
    run(sheet, (double t) => {'y': drop * (1 - Eases.cubicOut(t))});
    run(back, (double t) {
      final e = _smooth(_span(t, 0.45, 1));
      return {'x': -20 * (1 - e), 'opacity': e};
    });
    run(title, (double t) {
      final e = _smooth(_span(t, 0.4, 1));
      return {'x': 18 * (1 - e), 'opacity': e};
    });
    // It arcs up into the header, and grows a little past its size there and back.
    run(header, (double t) {
      final e = Eases.cubicInOut(_clamp(t));
      final g = _backOut(_span(t, 0.1, 1), 2.4);
      return {
        'x': dx * (1 - e),
        'y': dy * (1 - e) - 70 * math.sin(math.pi * e),
        'scale': from + (1 - from) * g,
      };
    });
  }

  return {
    'route': (double t) => route.set(t),
    'open': (double sheetDrop, double fromDx, double fromDy, double scale) {
      drop = sheetDrop;
      dx = fromDx;
      dy = fromDy;
      from = scale;
      // Out of sight still: the sheet below, the header's sack under the button it grows from.
      // Each jumps to this page's start, which shows none.
      for (final element in [sheet, header]) {
        element.cut();
      }
    },
  };
}

/// Three lines of a sack springing in one after another, and the middle one thrown out, for
/// `gerak_flutter:check` (tool/sack_lines.json). The inputs: `enter()` and `remove()`.
MotionInputs sackLinesChecked<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  final lines = <Element<N>>[];
  return {
    // Each line's element is made as its line comes, its first pose the enter's.
    'enter': () {
      for (var i = 0; i < 3; i++) {
        lines.add(
          engine.element(scene.node('line $i'), const {})
            ..run(lineEnter, lineFirstMs + i * lineStaggerMs),
        );
      }
    },
    'remove': () => lines[1].removeWith(throwOut, lineThrow),
  };
}

/// As [sackWith], with reduced motion.
MotionInputs sackCalmChecked<N>(MotionScene<N> scene) =>
    sackWith(scene, calm: true);
