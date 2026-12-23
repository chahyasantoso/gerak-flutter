import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

/// How long the sack's page takes to open and to close, in ms; with reduced motion, both.
const sackOpenMs = 520;
const sackCloseMs = 420;
const sackCalmMs = 220;

/// How much later each line of the sack comes in than the one above it, in ms, as the page opens.
const lineStaggerMs = 55.0;

/// How far right of its place a line starts as the page opens, in px.
const lineTrail = 90.0;

/// How long a line takes to spring in, in ms.
const lineEnterMs = 460.0;

/// How long a line taken out flies before it is gone, in ms; with reduced motion, it fades.
const lineThrowMs = 520.0;
const lineFadeMs = 160.0;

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
  return pose(
    y: 36 * (1 - _backOut(u, 1.2)),
    opacity: _smooth(_clamp((t - delay) / 180)),
  );
}, name: 'line enter');

/// A line comes in with the opening page: it trails the page a little on the right and catches up
/// after [delay] ms, overshooting its place a little. It never fades, as the page is drawn anew in
/// every frame of its slide, and a fade would cost each line a layer of its own on top.
final lineArrive = Move<double>((t, _, delay, _) {
  if (t >= delay + lineEnterMs + 1) return null;
  final u = _clamp((t - delay) / lineEnterMs);
  return pose(x: lineTrail * (1 - _backOut(u, 1.2)));
}, name: 'line arrive');

/// A line taken out with reduced motion: it fades where it is, an exit for `removeWith`.
final lineFade = Move<double>((t, start, ms, _) {
  if (t >= ms + 1) return null;
  return pose(
    opacity: start.pose.valueOf(PoseKey.opacity) * (1 - _clamp(t / ms)),
  );
}, name: 'line fade');

/// With reduced motion, a line that moved up into a place taken out: unseen for its first two
/// frames, as the list lays out without the line, then fading in where it now is.
final lineShow = Move<double>((t, _, ms, _) {
  if (t >= ms + 35) return null;
  return pose(opacity: _clamp((t - 34) / ms));
}, name: 'line show');

/// The throw a line taken out leaves with: off to the right and up, turning, falling and fading.
const lineThrow = ThrowOutParams(
  vx: 760,
  vy: -380,
  ms: lineThrowMs,
  spin: 140,
  gravity: 2200,
);

/// How a line that was swiped aside leaves: on to the left at the finger's [speed] in px a second,
/// but no slower than a flick, fading.
ThrowOutParams lineAside(double speed) => ThrowOutParams(
  vx: math.min(speed, -1100),
  vy: 0,
  ms: lineAsideMs,
  gravity: 0,
);

/// How long a line swiped aside takes to leave, in ms.
const lineAsideMs = 320.0;

/// How far left a line is pulled before it goes, and how fast a flick takes it out from less, in
/// px and px a second.
const lineAsideAt = 110.0;
const lineAsideFling = 800.0;

/// The spring the lines slide on to their new places as lines come and go.
final lineSlideSpring = GerakMotion.standardDefaults.spatial.normal;

/// The motion of the sack's page, on its route's number: 0 with the page shut, 1 with it open, and
/// every number between as the route plays, is swiped back by hand, or reverses. Each pose is a
/// function of that number.
///
/// The nodes:
/// - `sack scrim`: over the page below it, which dims.
/// - `sack sheet`: the page, which slides in from the right.
/// - `sack back`: the back button.
/// - `sack header`: the big sack in the header, drawn over the sheet. It grows out of the sack
///   button that was tapped: it starts where that button is, at its size, and arcs into the header.
/// - `sack title`: the header's words.
///
/// The inputs:
/// - `route(t)`: the route's number.
/// - `open(width, dx, dy, from)`: the page opens; its sheet starts `width` px to the right, and
///   the header's sack `dx`, `dy` px from its own place, at `from` of its size.
MotionInputs sackWith<N>(MotionScene<N> scene, {bool calm = false}) {
  final engine = scene.engine;
  final route = engine.value(0);
  var width = 400.0;
  var dx = 0.0, dy = 0.0, from = 1.0;

  Element<N> on(String name, [Pose rest = const {}]) =>
      engine.element(scene.node(name), rest);

  final scrim = on('sack scrim');
  final sheet = on('sack sheet');
  final back = on('sack back');
  final header = on('sack header');
  final title = on('sack title');

  void run(Element<N> element, Pose Function(double t) at) =>
      element.run(onValue, at, time: route);

  run(scrim, (t) => pose(opacity: _smooth(_span(t, 0, 0.7))));
  if (calm) {
    for (final element in [sheet, back, header]) {
      run(element, (t) => pose(opacity: t));
    }
  } else {
    run(sheet, (t) => pose(x: width * (1 - Eases.cubicOut(t))));
    run(back, (t) {
      final e = _smooth(_span(t, 0.45, 1));
      return pose(x: -20 * (1 - e), opacity: e);
    });
    run(title, (t) {
      final e = _smooth(_span(t, 0.4, 1));
      return pose(x: 18 * (1 - e), opacity: e);
    });
    // It arcs into the header, and grows a little past its size there and back.
    run(header, (t) {
      final e = Eases.cubicInOut(_clamp(t));
      final g = _backOut(_span(t, 0.1, 1), 2.4);
      return pose(
        x: dx * (1 - e),
        y: dy * (1 - e) - 70 * math.sin(math.pi * e),
        scale: from + (1 - from) * g,
      );
    });
  }

  return {
    'route': (double t) => route.set(t),
    'open': (double screen, double fromDx, double fromDy, double scale) {
      width = screen;
      dx = fromDx;
      dy = fromDy;
      from = scale;
      // Out of sight still, or on the button it grows from: each jumps to this page's start.
      for (final element in [sheet, header]) {
        element.cut();
      }
    },
  };
}

/// Three lines of a sack coming in one after another, and the middle one thrown out, for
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
            ..run(lineArrive, i * lineStaggerMs),
        );
      }
    },
    'remove': () => lines[1].removeWith(throwOut, lineThrow),
  };
}

/// As [sackWith], with reduced motion.
MotionInputs sackCalmChecked<N>(MotionScene<N> scene) =>
    sackWith(scene, calm: true);
