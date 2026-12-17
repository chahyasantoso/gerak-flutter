import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

/// What the order page says at its top, one letter a node.
const orderTitle = 'Merry Christmas!';

/// How many letters [orderTitle] has (spaces are not letters), and how many characters an order
/// number has ("TB-" and six).
const orderTitleLetters = 15;
const orderNumberLength = 9;

/// How many sparks burst from the Place order button.
const orderSparks = 18;

/// Where the order page puts things, in its panel's own px: the panel covers the checkout's sheet
/// below its header. `title` is the title's top, `number` the number's row, `note` the line under
/// it, `button` the top of "Back to the shop", `sack` the sack's middle; `burst` is the middle
/// of the button, where Place order was.
typedef OrderLayout = ({
  double width,
  double height,
  double title,
  double label,
  double number,
  double note,
  double button,
  OrderPoint sack,
  OrderPoint burst,
});

/// A point in the order panel's px.
typedef OrderPoint = ({double x, double y});

/// The height of the title's line, the number's row and "Back to the shop".
const orderTitleHeight = 46.0;
const orderNumberHeight = 32.0;
const orderButtonHeight = 48.0;

/// The order page's layout in a panel [width] by [height] px, with [bottom] px for the system's
/// bar below it.
OrderLayout orderLayout(double width, double height, double bottom) {
  const title = 22.0;
  const label = title + orderTitleHeight + 10;
  const number = label + 20;
  const note = number + orderNumberHeight + 8;
  final button = height - math.max(bottom, 12) - orderButtonHeight;
  // The sack sits halfway between the note's two lines and the button.
  final sackY = math.max(note + 110, (note + 44 + button) / 2);
  return (
    width: width,
    height: height,
    title: title,
    label: label,
    number: number,
    note: note,
    button: button,
    sack: (x: width / 2, y: sackY),
    burst: (x: width / 2, y: button + orderButtonHeight / 2),
  );
}

/// When the sleigh sets off, after the page starts; how long it takes to swoop down to the sack,
/// how long it waits there while the sack hops in, and how long it takes to climb away, in ms.
const sleighAtMs = 1500.0;
const sleighDownMs = 1200.0;
const sleighWaitMs = 260.0;
const sleighUpMs = 1300.0;

/// How big the sleigh is drawn on the order page.
const sleighScale = 1.4;

/// Where the sack sits in the sleigh, from the sleigh's own origin, in px.
const _seat = (x: -30.0 * sleighScale, y: -6.0);

double _clamp(double t) => t < 0 ? 0 : (t > 1 ? 1 : t);

double _span(double t, double from, double ms) => _clamp((t - from) / ms);

double _smooth(double u) => u * u * (3 - 2 * u);

/// Overshoots a little and settles, like a back-out ease.
double _backOut(double u) {
  const c1 = 1.70158, c3 = c1 + 1;
  final v = u - 1;
  return 1 + c3 * v * v * v + c1 * v * v;
}

/// A letter of the title: after `delay` ms it drops from above, tipped, lands with a little
/// overshoot, then swings on its top like an ornament and comes to rest. `side` (1 or -1) is which
/// way it tips. With `calm`, it only fades in.
typedef LetterParams = ({double delay, double side, bool calm});

const _letterDropMs = 480.0;
const _letterSwingMs = 1400.0;
const _letterRise = -36.0;
const _letterTip = 14.0;

/// The pose a title letter starts in, before it drops: above its place and tipped.
Pose letterStart(double side, {required bool calm}) => calm
    ? const {'opacity': 0}
    : {'y': _letterRise, 'rotate': -_letterTip * side, 'opacity': 0};

final letterDrop = Move<LetterParams>((t, _, p, _) {
  final s = t - p.delay;
  if (p.calm) {
    if (s >= 241) return null;
    return {'opacity': _smooth(_span(s, 0, 240))};
  }
  if (s >= _letterDropMs + _letterSwingMs + 1) return null;
  if (s <= _letterDropMs) {
    final u = _clamp(s / _letterDropMs);
    final e = _backOut(u);
    return {
      'y': _letterRise * (1 - e),
      'rotate': -_letterTip * p.side * (1 - Eases.cubicOut(u)),
      'opacity': _smooth(_clamp(u / 0.4)),
    };
  }
  // The swing: it dies away, and is nought at its end.
  final w = s - _letterDropMs;
  final fade = 1 - _clamp(w / _letterSwingMs);
  final swing =
      9 * p.side * math.exp(-w / 380) * math.sin(2 * math.pi * w / 520) * fade;
  return {'y': 0, 'rotate': swing, 'opacity': 1};
}, name: 'letter drop');

/// A character of the order number: after `delay` ms it rolls down into its slot from above,
/// overshoots a little and settles. With `calm`, it only fades in.
typedef DigitParams = ({double delay, bool calm});

const _digitMs = 380.0;
const _digitRise = -26.0;

/// The pose a number's character starts in, above its slot.
Pose digitStart({required bool calm}) =>
    calm ? const {'opacity': 0} : const {'y': _digitRise, 'opacity': 0};

final digitRoll = Move<DigitParams>((t, _, p, _) {
  final s = t - p.delay;
  if (p.calm) {
    if (s >= 221) return null;
    return {'opacity': _smooth(_span(s, 0, 220))};
  }
  if (s >= _digitMs + 1) return null;
  final u = _clamp(s / _digitMs);
  return {
    'y': _digitRise * (1 - _backOut(u)),
    'opacity': _smooth(_clamp(u / 0.35)),
  };
}, name: 'digit roll');

/// Something that rises a little into place as it fades in, after `delay` ms, over `ms`; `rise`
/// is how far below its place it starts (0 with reduced motion: it only fades).
typedef RiseParams = ({double delay, double ms, double rise});

final riseIn = Move<RiseParams>((t, _, p, _) {
  final s = t - p.delay;
  if (s >= p.ms + 1) return null;
  final u = _clamp(s / p.ms);
  return {'y': p.rise * (1 - Eases.cubicOut(u)), 'opacity': _smooth(u)};
}, name: 'rise in');

/// Fades in over `ms` after `delay` ms, staying where it is.
typedef FadeParams = ({double delay, double ms});

/// Fades in where it is: the calm sack.
final fadeIn = Move<FadeParams>((t, _, p, _) {
  final s = t - p.delay;
  if (s >= p.ms + 1) return null;
  return {'opacity': _smooth(_clamp(s / p.ms))};
}, name: 'fade in');

/// The sack's way: it pops up where it sits after `delay` ms, then, once the sleigh is over it,
/// hops into the sleigh and rides away in it along [OrderFlight]'s paths.
typedef SackParams = ({double delay, OrderFlight flight});

/// The sleigh's two paths, down to the sack and up and away, and where the sack sits.
final class OrderFlight {
  final MotionPath down;
  final MotionPath up;
  final OrderPoint sack;

  OrderFlight._(this.down, this.up, this.sack);

  /// The flight for [layout]: from above the sheet's left, down to just over the sack, then up
  /// and off past the screen's right.
  factory OrderFlight.of(OrderLayout layout) {
    final w = layout.width;
    final sack = layout.sack;
    // The sleigh's origin when its seat is over the sack.
    final over = (x: sack.x - _seat.x, y: sack.y + _seat.y - 10);
    return OrderFlight._(
      pathOf([
        Cubic(
          -140,
          -170,
          w * 0.05,
          -40,
          over.x - 170,
          over.y + 6,
          over.x,
          over.y,
        ),
      ]),
      pathOf([
        Cubic(
          over.x,
          over.y,
          over.x + 170,
          over.y - 6,
          w - 20,
          -50,
          w + 150,
          -220,
        ),
      ]),
      sack,
    );
  }

  /// The sleigh's pose [s] ms into its flight, or null once it is gone.
  Pose? sleighAt(double s) {
    if (s >= sleighDownMs + sleighWaitMs + sleighUpMs + 1) return null;
    final at = _sample(s);
    return {
      'x': at.x,
      'y': at.y,
      'rotate': at.heading.clamp(-28.0, 28.0),
      'scale': sleighScale,
      // It fades in and out off the screen, where it starts and ends.
      'opacity':
          _smooth(_clamp(s / _offFade)) *
          _smooth(
            _clamp((sleighDownMs + sleighWaitMs + sleighUpMs - s) / _offFade),
          ),
    };
  }

  PathSample _sample(double s) {
    if (s < sleighDownMs) {
      return down.sample(Eases.cubicOut(_clamp(s / sleighDownMs)));
    }
    final w = s - sleighDownMs - sleighWaitMs;
    // It waits where the swoop ended; the climb sets off the same way.
    if (w <= 0) return down.sample(1);
    return up.sample(Eases.cubicIn(_clamp(w / sleighUpMs)));
  }

  /// Where the sack is when it rides in the sleigh at [s] ms into the flight.
  ({double x, double y}) seatAt(double s) {
    final at = _sample(s);
    return (x: at.x + _seat.x, y: at.y - _seat.y + 4);
  }
}

/// The pose the sack starts in, small and unseen where it sits.
Pose sackStart(OrderPoint sack) => {
  'x': sack.x,
  'y': sack.y + 12,
  'scale': 0,
  'opacity': 0,
};

final sackRide = Move<SackParams>((t, _, p, _) {
  final sack = p.flight.sack;
  final s = t - p.delay;
  // It pops up where it sits.
  const popMs = 420.0;
  final pop = _clamp(s / popMs);
  final rest = {
    'x': sack.x,
    'y': sack.y + 12 * (1 - Eases.cubicOut(pop)),
    'scale': _backOut(pop),
    'opacity': _smooth(_clamp(pop / 0.5)),
  };
  final f = t - sleighAtMs;
  if (f < sleighDownMs - 260) return rest;
  if (f < sleighDownMs) {
    // It wriggles as the sleigh comes.
    final w = (f - (sleighDownMs - 260)) / 260;
    return {...rest, 'rotate': 6 * math.sin(w * math.pi * 3)};
  }
  final total = sleighDownMs + sleighWaitMs + sleighUpMs;
  if (f >= total + 1) return null;
  final seat = p.flight.seatAt(f);
  if (f < sleighDownMs + sleighWaitMs) {
    // It hops up into the seat.
    final u = _clamp((f - sleighDownMs) / sleighWaitMs);
    final hop = math.sin(math.pi * u) * 26;
    return {
      'x': sack.x + (seat.x - sack.x) * _smooth(u),
      'y': sack.y + (seat.y - sack.y) * _smooth(u) - hop,
      'scale': 1 - 0.15 * _smooth(u),
      'rotate': 0,
      'opacity': 1,
    };
  }
  return {
    'x': seat.x,
    'y': seat.y,
    'scale': 0.85,
    'rotate': 0,
    // It goes with the sleigh, fading off the screen.
    'opacity': _smooth(_clamp((total - f) / _offFade)),
  };
}, name: 'sack ride');

/// How long the sleigh, and the sack in it, take to fade in or out off the screen, in ms.
const _offFade = 150.0;

/// The sleigh's flight, after `sleighAtMs`.
final sleighSwoop = Move<OrderFlight>((t, _, flight, _) {
  final s = t - sleighAtMs;
  if (s < 0) return flight.sleighAt(0)!..['opacity'] = 0;
  return flight.sleighAt(s);
}, name: 'sleigh swoop');

/// The order page: it comes over the checkout's sheet once the order goes through.
///
/// The nodes:
/// - `order panel`: the page, over the checkout's steps; it rises a little as it fades in.
/// - `order letter 0` to `14`: "Merry Christmas!", letter by letter; each drops in tipped and
///   swings on its top like an ornament, one after another.
/// - `order digit 0` to `8`: the order number; each character rolls down into its slot.
/// - `order label`: "Your order number", over it. `order note`: the line under the number.
///   `order home`: "Back to the shop".
/// - `order spark 0` to `17`: stars and snowflakes thrown up from where Place order was.
/// - `order sack`: the sack of toys, which pops up, then hops into the sleigh.
/// - `order sleigh`: Santa's sleigh, which swoops down from the sky over the sheet, waits while
///   the sack hops in, and climbs away off the screen's right.
///
/// With [calm] (reduced motion) nothing bursts and no sleigh comes: the panel, the letters, the
/// number, the note, the button and the sack only fade in, and the sack stays.
///
/// The inputs:
/// - `start(width, height, bottom)`: the order went through; the page is `width` by `height`
///   px with `bottom` px for the system's bar.
/// - `clear`: the page is gone; everything on it goes.
MotionInputs orderWith<N>(MotionScene<N> scene, {bool calm = false}) {
  final engine = scene.engine;
  final made = <Element<N>>[];

  Element<N> on(String name, Pose rest) {
    final element = engine.element(scene.node(name), rest);
    made.add(element);
    return element;
  }

  void clear() {
    for (final element in made) {
      element.remove();
    }
    made.clear();
  }

  return {
    'start': (double width, double height, double bottom) {
      clear();
      final layout = orderLayout(width, height, bottom);
      const lift = 18.0;
      on(
        'order panel',
        calm ? const {'opacity': 0} : const {'y': lift, 'opacity': 0},
      ).run(riseIn, (delay: 0.0, ms: 260.0, rise: calm ? 0.0 : lift));
      for (var i = 0; i < orderTitleLetters; i++) {
        final side = i.isEven ? 1.0 : -1.0;
        on('order letter $i', letterStart(side, calm: calm)).run(letterDrop, (
          delay: calm ? 150.0 + i * 25 : 250.0 + i * 55,
          side: side,
          calm: calm,
        ));
      }
      for (var i = 0; i < orderNumberLength; i++) {
        on('order digit $i', digitStart(calm: calm)).run(digitRoll, (
          delay: calm ? 500.0 + i * 20 : 1000.0 + i * 60,
          calm: calm,
        ));
      }
      on(
        'order label',
        calm ? const {'opacity': 0} : const {'y': 6, 'opacity': 0},
      ).run(riseIn, (
        delay: calm ? 450.0 : 900.0,
        ms: 260.0,
        rise: calm ? 0.0 : 6.0,
      ));
      on(
        'order note',
        calm ? const {'opacity': 0} : const {'y': 10, 'opacity': 0},
      ).run(riseIn, (
        delay: calm ? 700.0 : 1500.0,
        ms: 320.0,
        rise: calm ? 0.0 : 10.0,
      ));
      on(
        'order home',
        calm ? const {'opacity': 0} : const {'y': 14, 'opacity': 0},
      ).run(riseIn, (
        delay: calm ? 800.0 : 1700.0,
        ms: 340.0,
        rise: calm ? 0.0 : 14.0,
      ));
      final sack = layout.sack;
      if (calm) {
        on('order sack', {
          'x': sack.x,
          'y': sack.y,
          'opacity': 0,
        }).run(fadeIn, (delay: 400.0, ms: 300.0));
        return;
      }
      final flight = OrderFlight.of(layout);
      on(
        'order sack',
        sackStart(sack),
      ).run(sackRide, (delay: 450.0, flight: flight));
      on('order sleigh', {
        ...flight.sleighAt(0)!,
        'opacity': 0,
      }).run(sleighSwoop, flight);
      // The sparks fly up from where Place order was, fanned out, each its own way.
      final burst = layout.burst;
      for (var i = 0; i < orderSparks; i++) {
        final share = i / (orderSparks - 1);
        final wobble = math.sin(i * 12.9898) * 0.18;
        final angle = -math.pi / 2 + (share - 0.5) * math.pi * 1.25 + wobble;
        final speed = 300 + 180 * ((i * 0.618) % 1);
        // Each throws itself out and goes: not kept with the rest.
        engine
            .element(scene.node('order spark $i'), {
              'x': burst.x,
              'y': burst.y,
              'rotate': ((i * 37) % 90).toDouble(),
              'scale': 0.7 + 0.6 * ((i * 0.381) % 1),
              'opacity': 1,
            })
            .removeWith(
              throwOut,
              ThrowOutParams(
                vx: math.cos(angle) * speed,
                vy: math.sin(angle) * speed,
                gravity: 760,
                spin: (i.isEven ? 1.0 : -1.0) * (200 + (i * 53) % 260),
                ms: 1100,
              ),
            );
      }
    },
    'clear': (double _) => clear(),
  };
}

/// As [orderWith], with reduced motion.
MotionInputs orderCalmChecked<N>(MotionScene<N> scene) =>
    orderWith(scene, calm: true);
