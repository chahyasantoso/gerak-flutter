import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'sack_motion.dart' show lineFadeMs, lineShow;

/// How long the checkout takes to open and to close, in ms; with reduced motion, both.
const checkoutOpenMs = 520;
const checkoutCloseMs = 420;
const checkoutCalmMs = 220;

/// How long the pages take to slide to another step, in ms; with reduced motion they fade out
/// and in instead, over [stepCalmMs].
const stepMs = 380;
const stepCalmMs = 240;

/// How many steps the checkout has.
const stepCount = 3;

/// How many fields the checkout's form has, each with its own node to shake.
const fieldCount = 9;

/// A field with a problem shakes: knocked sideways, it rings and settles in about half a second.
const fieldShake = KickParams(speed: {'x': -380}, stiffness: 1100, damping: 15);

/// How much later each field shakes than the one above it, in ms.
const shakeStaggerMs = 45.0;

/// How long the gift note takes to come in, in ms.
const noteEnterMs = 360.0;

/// A pose as a function of a value's number: the value drives the run, so its `t` is the number.
final _onValue = Move<Pose Function(double t)>(
  (t, _, at, _) => at(t),
  name: 'on value',
);

double _clamp(double t) => t < 0 ? 0 : (t > 1 ? 1 : t);

double _span(double t, double from, double to) =>
    _clamp((t - from) / (to - from));

double _smooth(double u) => u * u * (3 - 2 * u);

/// Waits [ms] in place doing nothing, then ends: a pause before a run on the same lane.
/// With reduced motion, the pages for another step: out over the first half of [ms], when the
/// pages change, and in over the second.
final pagesTurn = Move<double>((t, _, ms, _) {
  if (t >= ms + 1) return null;
  return {'opacity': (1 - 2 * _clamp(t / ms)).abs()};
}, name: 'pages turn');

/// The gift note comes in under the switch: from a little above, fading in. Before it shows its
/// element is made with this run, so it is unseen until its first frame.
final noteEnter = Move<double>((t, _, ms, _) {
  if (t >= ms + 1) return null;
  final u = _clamp(t / ms);
  return {
    'y': -14 * (1 - Eases.cubicOut(u)),
    'opacity': _smooth(_span(t, 0, ms * 0.7)),
  };
}, name: 'note enter');

/// The checkout's motion. Like the sack's page, its opening and closing are poses of its route's
/// number (0 shut, 1 open), so a swipe back by hand plays them by hand.
///
/// The nodes:
/// - `checkout scrim`: over the sack's page, which dims.
/// - `checkout sheet`: the page, which slides in from the right.
/// - `checkout back`, `checkout title`: the back button and the title.
/// - `checkout total`: the order's total. It lifts out of the sack's subtotal, where it starts,
///   and arcs up into the header. Closing from fully open, it rides out with the sheet.
/// - `checkout steps`: the step bar. `step pill` is its highlight, at the step the pages show
///   and stretching as it slides between two; with reduced motion `step pill 0` to `2` fade
///   in and out in place. `step on 0` to `2` are the steps' names drawn light, for over the
///   highlight: each shows as the highlight comes to its step.
/// - `checkout pages`: the steps' pages; with reduced motion they fade out and in for a step.
/// - `field 0` to `field 8`: the form's fields, by `Field.index`, each shaking on its own lane.
/// - `card front`, `card back`: the payment card's faces, turned about the vertical with a
///   `depth` each for a `DepthStack`, so the face towards the eye draws over the other.
/// - `delivery pick`: the highlight round the chosen delivery, which springs to it.
/// - `gift note`: the gift note's field, made as it comes in.
///
/// The inputs:
/// - `route(t)`: the route's number.
/// - `size(slot)`: the width of a step in the bar.
/// - `open(width, dx, dy)`: the checkout opens; its sheet starts `width` px to the right, and
///   its total `dx`, `dy` px from its own place.
/// - `steps(share)`: how far the pages are through the steps, 0 at the first and 1 at the last,
///   when no [steps] value is given.
/// - `turn(step)`: with reduced motion, the pages fade out and in for another step, which they
///   show from halfway.
/// - `shake(field, delay)`: field `field` shakes after `delay` ms.
/// - `leave()`: the page starts closing from fully open, so the total rides out with the
///   sheet from here on, until the next `open`.
/// - `flip(side)`: the card turns to its back (1) or its front (0).
/// - `pick(dy, jump)`: the delivery's highlight springs `dy` px down from its place, or is put
///   there at once when `jump` is 1.
/// - `note(how)`: the gift note comes in (1), is there at once (2), fades in (3), or goes (0).
/// - `show`: the delivery's highlight hides for two frames and fades in where it now is, as the
///   choices move under it with reduced motion.
MotionInputs checkoutWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  Value? steps,
}) {
  final engine = scene.engine;
  final route = engine.value(0);
  final share = steps ?? engine.value(0);
  // With reduced motion the step bar crossfades as quickly as the pages; the pages scroll, and
  // the pill follows them, otherwise.
  final shown = calm
      ? engine.smooth(share, stiffness: 900, damping: 60)
      : share;
  final side = engine.value(0);
  // With reduced motion the card's faces crossfade, quickly and without overshoot.
  final turned = calm
      ? engine.smooth(side, stiffness: 400, damping: 40)
      : engine.smooth(side, stiffness: 170, damping: 22);
  var width = 400.0, slot = 100.0;
  var dx = 0.0, dy = 0.0;
  // Whether the page is closing from fully open: the total then rides out with the sheet,
  // instead of arcing back down over the fields to the sack's subtotal.
  var leaving = false;

  Element<N> on(String name, [Pose rest = const {}]) =>
      engine.element(scene.node(name), rest);

  final scrim = on('checkout scrim');
  final sheet = on('checkout sheet');
  final back = on('checkout back');
  final title = on('checkout title');
  final total = on('checkout total');
  final bar = on('checkout steps');
  final pages = on('checkout pages');
  final front = on('card front');
  final rear = on('card back');
  final pick = on('delivery pick')..lane('show', mode: LaneMode.add);
  final fields = [
    for (var i = 0; i < fieldCount; i++)
      on('field $i')..lane('shake', mode: LaneMode.add),
  ];
  Element<N>? note;

  void run(Element<N> element, Pose Function(double t) at, {Signal? time}) =>
      element.run(_onValue, at, time: time ?? route);

  run(scrim, (t) => {'opacity': _smooth(_span(t, 0, 0.7))});
  if (calm) {
    for (final element in [sheet, back, title, total, bar]) {
      run(element, (t) => {'opacity': t});
    }
  } else {
    run(sheet, (t) => {'x': width * (1 - Eases.cubicOut(t))});
    run(back, (t) {
      final e = _smooth(_span(t, 0.45, 1));
      return {'x': -20 * (1 - e), 'opacity': e};
    });
    run(title, (t) {
      final e = _smooth(_span(t, 0.4, 1));
      return {'x': 18 * (1 - e), 'opacity': e};
    });
    run(bar, (t) {
      final e = _smooth(_span(t, 0.5, 1));
      return {'y': 10 * (1 - e), 'opacity': e};
    });
    run(total, (t) {
      if (leaving) {
        // Out with the sheet, fading as it nears the edge, so nothing shows where it lands.
        return {
          'x': width * (1 - Eases.cubicOut(t)),
          'opacity': _smooth(_span(t, 0, 0.4)),
        };
      }
      final e = Eases.cubicInOut(_clamp(t));
      final arc = math.sin(math.pi * e);
      return {
        'x': dx * (1 - e),
        'y': dy * (1 - e) - 60 * arc,
        'scale': 1 + 0.15 * arc,
      };
    });
  }

  // The step bar's highlight follows the pages, and each step's name turns light under it.
  for (var i = 0; i < stepCount; i++) {
    run(
      on('step on $i'),
      (s) => {'opacity': _clamp(1 - (s * (stepCount - 1) - i).abs())},
      time: shown,
    );
  }
  if (calm) {
    for (var i = 0; i < stepCount; i++) {
      run(
        on('step pill $i'),
        (s) => {'opacity': _clamp(1 - (s * (stepCount - 1) - i).abs())},
        time: shown,
      );
    }
  } else {
    run(on('step pill'), (s) {
      final at = s * (stepCount - 1);
      final between = at - at.floorToDouble();
      return {'x': at * slot, 'scaleX': 1 + 0.45 * math.sin(math.pi * between)};
    }, time: shown);
  }

  // The card's faces: the front turned by the side's angle, the back half a turn on from it.
  run(front, (s) {
    if (calm) return {'opacity': 1 - s};
    final turn = 180 * s;
    return {'rotateY': turn, 'depth': math.cos(turn * math.pi / 180)};
  }, time: turned);
  run(rear, (s) {
    if (calm) return {'opacity': s};
    final turn = 180 * s - 180;
    return {'rotateY': turn, 'depth': math.cos(turn * math.pi / 180)};
  }, time: turned);

  return {
    'route': (double t) => route.set(t),
    'size': (double step) => slot = step,
    'open': (double screen, double fromDx, double fromDy) {
      width = screen;
      dx = fromDx;
      dy = fromDy;
      leaving = false;
      // Out of sight still, or on the sack's own subtotal: each jumps to this page's start.
      for (final element in [sheet, total]) {
        element.cut();
      }
    },
    if (steps == null) 'steps': (double at) => share.set(at),
    'turn': (double _) => pages.run(pagesTurn, stepCalmMs.toDouble()),
    'shake': (double field, double delay) {
      final element = fields[field.round()];
      element.run(
        kick,
        fieldShake,
        lane: 'shake',
        at: engine.time().current + delay,
      );
    },
    'leave': (double _) => leaving = true,
    'flip': (double to) => side.set(to),
    'show': (double _) => pick
      ..cut()
      ..run(lineShow, lineFadeMs, lane: 'show'),
    'pick': (double offset, double jump) {
      if (jump == 1) {
        pick
          ..cut()
          ..run(
            springTo,
            SpringToParams(to: {'y': offset}, stiffness: 100000, damping: 2000),
          );
      } else {
        pick.run(
          springTo,
          SpringToParams(to: {'y': offset}, stiffness: 260, damping: 24),
        );
      }
    },
    'note': (double shows) {
      if (shows == 1) {
        note?.remove();
        note = on('gift note')..run(noteEnter, noteEnterMs);
      } else if (shows == 2) {
        // There at once, as the checkout opens with gift wrap on.
        note?.remove();
        note = on('gift note');
      } else if (shows == 3) {
        // With reduced motion it only fades in.
        note?.remove();
        note = on('gift note')..run(lineShow, lineFadeMs);
      } else {
        note?.remove();
        note = null;
      }
    },
  };
}

/// As [checkoutWith], with reduced motion.
MotionInputs checkoutCalmChecked<N>(MotionScene<N> scene) =>
    checkoutWith(scene, calm: true);
