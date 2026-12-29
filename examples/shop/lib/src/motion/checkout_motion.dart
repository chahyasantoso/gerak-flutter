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

/// How far the step bar's highlight stands in from its step, in px.
const stepPillInset = 3.0;

/// How many fields the checkout's form has, each with its own node to shake.
const fieldCount = 9;

const _fieldShakeSpring = SpringOptions(stiffness: 1100, damping: 15);
const _stepCalmSpring = SpringOptions(stiffness: 900, damping: 60);
const _calmFadeSpring = SpringOptions(stiffness: 400, damping: 40);
const _cardFlipSpring = SpringOptions(stiffness: 170, damping: 22);
const _ticketSpring = SpringOptions(stiffness: 190, damping: 21);
const _paidPopSpring = SpringOptions(stiffness: 420, damping: 15);
const _pickSpring = SpringOptions(stiffness: 260, damping: 24);

/// A field with a problem shakes: knocked sideways, it rings and settles in about half a second.
const fieldShake = KickParams(
  speed: {PoseKey.x: -380},
  spring: _fieldShakeSpring,
);

/// How much later each field shakes than the one above it, in ms.
const shakeStaggerMs = 45.0;

/// How long the gift note takes to come in, in ms.
const noteEnterMs = 360.0;

/// How big the QRIS code is drawn, in px, and how far its shutter slides down off it.
const qrisCodeSize = 184.0;
const qrisShutterTravel = qrisCodeSize + 6;

/// How long the QRIS code takes to print in under its shutter, in ms, once the ticket has
/// risen most of the way, [qrisPrintDelayMs] after it starts to.
const qrisPrintMs = 1100.0;
const qrisPrintDelayMs = 280.0;

double _clamp(double t) => t < 0 ? 0 : (t > 1 ? 1 : t);

double _span(double t, double from, double to) =>
    _clamp((t - from) / (to - from));

double _smooth(double u) => u * u * (3 - 2 * u);

/// Waits [ms] in place doing nothing, then ends: a pause before a run on the same lane.
/// With reduced motion, the pages for another step: out over the first half of [ms], when the
/// pages change, and in over the second.
final pagesTurn = Move<double>((t, _, ms, _) {
  if (t >= ms + 1) return null;
  return pose(opacity: (1 - 2 * _clamp(t / ms)).abs());
}, name: 'pages turn');

/// The gift note comes in under the switch: from a little above, fading in. Before it shows its
/// element is made with this run, so it is unseen until its first frame.
final noteEnter = Move<double>((t, _, ms, _) {
  if (t >= ms + 1) return null;
  final u = _clamp(t / ms);
  return pose(
    y: -14 * (1 - Eases.cubicOut(u)),
    opacity: _smooth(_span(t, 0, ms * 0.7)),
  );
}, name: 'note enter');

/// The QRIS code prints in: its shutter waits over the code for the [delay] in ms, then slides
/// down off it, a line at its top edge, to its rest below the code.
final qrisPrint = Move<double>((t, _, delay, _) {
  final end = delay + qrisPrintMs;
  if (t >= end + 1) return null;
  return pose(y: qrisShutterTravel * Eases.cubicInOut(_span(t, delay, end)));
}, name: 'qris print');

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
/// - `pay pick`: the highlight round the chosen way to pay, which springs sideways to it.
/// - `pay body`: what the payment step asks for the way chosen, made as it comes in.
/// - `qris veil`, `qris ticket`: the veil over the checkout and the ticket with the order's
///   QRIS code, which rises up the screen on a spring as the veil darkens, and drops away again.
/// - `qris shutter`: over the code, which slides down off it as the code prints in.
/// - `qris paid`, `qris waiting`: the tick that pops in once the code is paid, and the words
///   that wait for it, which fade.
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
/// - `payPick(dx, jump)`: the way to pay's highlight springs `dx` px right of its place, or is
///   put there at once when `jump` is 1.
/// - `payShow()`: what the payment step asks for comes in for the way just chosen.
/// - `qris(shows, drop)`: the QRIS ticket rises from `drop` px below its place and its code
///   prints in (1), or it drops away (0).
/// - `paid()`: the QRIS code was paid: the tick pops in.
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
  final shown = calm ? engine.smooth(share, spring: _stepCalmSpring) : share;
  final side = engine.value(0);
  // With reduced motion the card's faces crossfade, quickly and without overshoot.
  final turned = engine.smooth(
    side,
    spring: calm ? _calmFadeSpring : _cardFlipSpring,
  );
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
  final pick = on('delivery pick', const {PoseKey.y: 0})
    ..lane('show', mode: LaneMode.add);
  final payPick = on('pay pick', const {PoseKey.x: 0});
  var payBody = on('pay body');
  // Its rest is off the code, which shows whole without a run.
  final shutter = on('qris shutter', const {PoseKey.y: qrisShutterTravel});
  final qris = engine.value(0);
  final paid = engine.value(0);
  // The ticket rises on a spring that overshoots a little; the tick pops on a bouncier one. With
  // reduced motion both only fade, quickly.
  final ticketUp = engine.smooth(
    qris,
    spring: calm ? _calmFadeSpring : _ticketSpring,
  );
  final paidUp = engine.smooth(
    paid,
    spring: calm ? _calmFadeSpring : _paidPopSpring,
  );
  var drop = 800.0;
  final fields = [
    for (var i = 0; i < fieldCount; i++)
      on('field $i')..lane('shake', mode: LaneMode.add),
  ];
  Element<N>? note;

  void run(Element<N> element, Pose Function(double t) at, {Signal? time}) =>
      element.run(onValue, at, time: time ?? route);

  run(scrim, (t) => pose(opacity: _smooth(_span(t, 0, 0.7))));
  if (calm) {
    for (final element in [sheet, back, title, total, bar]) {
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
    run(bar, (t) {
      final e = _smooth(_span(t, 0.5, 1));
      return pose(y: 10 * (1 - e), opacity: e);
    });
    run(total, (t) {
      if (leaving) {
        // Out with the sheet, fading as it nears the edge, so nothing shows where it lands.
        return pose(
          x: width * (1 - Eases.cubicOut(t)),
          y: 0,
          scale: 1,
          opacity: _smooth(_span(t, 0, 0.4)),
        );
      }
      final e = Eases.cubicInOut(_clamp(t));
      final arc = math.sin(math.pi * e);
      return pose(
        x: dx * (1 - e),
        y: dy * (1 - e) - 60 * arc,
        scale: 1 + 0.15 * arc,
        opacity: 1,
      );
    });
  }

  // The step bar's highlight follows the pages, and each step's name turns light under it.
  for (var i = 0; i < stepCount; i++) {
    run(
      on('step on $i'),
      (s) => pose(opacity: _clamp(1 - (s * (stepCount - 1) - i).abs())),
      time: shown,
    );
  }
  void Function()? sizePill;
  if (calm) {
    for (var i = 0; i < stepCount; i++) {
      run(
        on('step pill $i'),
        (s) => pose(opacity: _clamp(1 - (s * (stepCount - 1) - i).abs())),
        time: shown,
      );
    }
  } else {
    final pill = on('step pill');
    Pose under(double s) {
      final at = s * (stepCount - 1);
      final between = at - at.floorToDouble();
      return pose(
        x: at * slot,
        width:
            (slot - 2 * stepPillInset) *
            (1 + 0.45 * math.sin(math.pi * between)),
      );
    }

    run(pill, under, time: shown);
    // It is as wide as its step, so another width shows at once.
    sizePill = () {
      pill.cut();
      run(pill, under, time: shown);
    };
  }

  run(on('qris veil'), (s) => pose(opacity: _clamp(s)), time: ticketUp);
  run(
    on('qris ticket'),
    (s) => calm
        ? pose(opacity: _clamp(s))
        : pose(y: drop * (1 - s), opacity: _smooth(_span(s, 0, 0.2))),
    time: ticketUp,
  );
  run(
    on('qris paid'),
    (p) => calm
        ? pose(opacity: _clamp(p))
        : pose(scale: math.max(0, p), opacity: _smooth(_span(p, 0, 0.3))),
    time: paidUp,
  );
  run(
    on('qris waiting'),
    (p) => pose(opacity: 1 - _clamp(2 * p)),
    time: paidUp,
  );

  // The card's faces: the front turned by the side's angle, the back half a turn on from it.
  run(front, (s) {
    if (calm) return pose(opacity: 1 - s);
    final turn = 180 * s;
    return pose(
      rotateY: turn,
      custom: {'depth': math.cos(turn * math.pi / 180)},
    );
  }, time: turned);
  run(rear, (s) {
    if (calm) return pose(opacity: s);
    final turn = 180 * s - 180;
    return pose(
      rotateY: turn,
      custom: {'depth': math.cos(turn * math.pi / 180)},
    );
  }, time: turned);

  return {
    'route': (double t) => route.set(t),
    'size': (double step) {
      if (step == slot) return;
      slot = step;
      sizePill?.call();
    },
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
      fields[field.round()].kick(
        fieldShake.speed,
        spring: fieldShake.spring,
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
      final target = pose(y: offset);
      if (jump == 1) {
        pick.set(target);
      } else {
        pick.springTo(target, spring: _pickSpring);
      }
    },
    'payPick': (double offset, double jump) {
      final target = pose(x: offset);
      if (jump == 1) {
        payPick.set(target);
      } else {
        payPick.springTo(target, spring: _pickSpring);
      }
    },
    'payShow': (double _) {
      payBody.remove();
      payBody = on('pay body')
        ..run(calm ? lineShow : noteEnter, calm ? lineFadeMs : noteEnterMs);
    },
    'qris': (double shows, double screen) {
      drop = screen;
      if (shows == 1) {
        paid.set(0, jump: true);
        qris.set(1);
        if (!calm) {
          shutter
            ..cut()
            ..run(qrisPrint, qrisPrintDelayMs);
        }
      } else {
        qris.set(0);
      }
    },
    'paid': (double _) => paid.set(1),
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
