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

/// The spring the sheet's height settles on as lines come and go: the one the lines slide up on,
/// so the two move as one.
final sackSizeSpring = GerakMotion.standardDefaults.spatial.normal;

/// How far the middle of the header's sack is below the sheet's top, in px.
const sackHeaderMiddle = 18 + 36.0;

/// The motion of the sack's sheet, on its route's number: 0 with the sheet shut, 1 with it open,
/// and every number between as the route plays, is swiped back by hand, or reverses. Each pose is
/// a function of that number, how tall the sheet is and how far a finger has pulled it down.
///
/// The nodes:
/// - `sack scrim`: over the page below it, which dims, and clears as the sheet is pulled down.
/// - `sack sheet`: the sheet, which rises, and follows the finger that pulls it down.
/// - `sack back`: the close button.
/// - `sack header`: the big sack in the header, drawn in the sheet. It grows out of the sack
///   button that was tapped: it starts where that button is, at its size, and arcs up into the
///   header, wherever the sheet is.
/// - `sack title`: the header's words.
///
/// The inputs:
/// - `route(t)`: the route's number.
/// - `open(screen, dx, y, from)`: the sheet opens on a screen `screen` px high; the header's sack
///   starts `dx` px from its own place, `y` px down the screen, at `from` of its size.
/// - `cut()`: the sheet is another height at once, on purpose.
/// - `size(height)`: how tall the sheet is, when no [size] is given.
/// - `pull(px)`: how far it is pulled down, when no [pulled] is given.
MotionInputs sackWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  Signal? size,
  Value? pulled,
}) {
  final engine = scene.engine;
  final route = engine.value(0);
  final ownSize = size == null ? engine.value(700) : null;
  final height = size ?? ownSize!;
  final pull = pulled ?? engine.value(0, min: 0);
  var screen = 800.0;
  var dx = 0.0, y = 0.0, from = 1.0;

  Element<N> on(String name, [Pose rest = const {}]) =>
      engine.element(scene.node(name), rest);

  final scrim = on('sack scrim')..lane('pull', mode: LaneMode.add);
  final sheet = on('sack sheet')..lane('pull', mode: LaneMode.add);
  final back = on('sack back');
  final header = on('sack header');
  final title = on('sack title');

  void run(Element<N> element, Pose Function(double t) at) =>
      element.run(onValue, at, time: route);

  run(scrim, (double t) => pose(opacity: _smooth(_span(t, 0, 0.7))));
  scrim.run(
    onValue,
    (double px) => pose(opacity: 1 - _clamp(px / math.max(height.current, 1))),
    lane: 'pull',
    time: pull,
  );
  sheet.run(
    onValue,
    (double px) => pose(y: px),
    lane: 'pull',
    time: pull,
  );
  if (calm) {
    run(sheet, (double t) => pose(opacity: t));
  } else {
    double below(double t) => height.current * (1 - Eases.cubicOut(t));
    run(sheet, (double t) => pose(y: below(t)));
    run(back, (double t) {
      final e = _smooth(_span(t, 0.45, 1));
      return pose(x: 20 * (1 - e), opacity: e);
    });
    run(title, (double t) {
      final e = _smooth(_span(t, 0.4, 1));
      return pose(x: 18 * (1 - e), opacity: e);
    });
    // It arcs up into the header, and grows a little past its size there and back. Its place is in
    // the sheet, so what the sheet has moved is taken off as far as the sack is not home yet.
    run(header, (double t) {
      final e = Eases.cubicInOut(_clamp(t));
      final g = _backOut(_span(t, 0.1, 1), 2.4);
      final home = screen - height.current + sackHeaderMiddle + pull.current;
      return pose(
        x: dx * (1 - e),
        y: (y - home) * (1 - e) - 70 * math.sin(math.pi * e) - below(t),
        scale: from + (1 - from) * g,
      );
    });
  }

  return {
    'route': (double t) => route.set(t),
    'open': (double high, double fromDx, double fromY, double scale) {
      screen = high;
      dx = fromDx;
      y = fromY;
      from = scale;
      // Out of sight still: the sheet below, the header's sack under the button it grows from.
      // Each jumps to this page's start, which shows none.
      for (final element in [sheet, header]) {
        element.cut();
      }
    },
    'cut': () {
      for (final element in [sheet, header, back, title]) {
        element.cut();
      }
    },
    if (ownSize != null) 'size': (double height) => ownSize.set(height),
    if (pulled == null) 'pull': (double px) => pull.set(px),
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
