import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'shop_front.dart' show standing, sunk;

/// How long the product page takes to open and to close, in ms; with reduced motion, both.
const productOpenMs = 650;
const productCloseMs = 520;
const productCalmMs = 240;

/// How far the shelf sinks and draws back while a product page is open, in scene units.
const shelfSinkY = -0.95;
const shelfSinkZ = 1.1;

/// How much bigger the toy stands on the turntable in each size.
const sizeScales = [1.0, 1.14];

/// How small the header's name and price get once the sheet scrolls up under it.
const headerNameShrink = 0.28;
const headerPriceShrink = 0.18;

/// A pose as a function of a value's number: the value drives the run, so its `t` is the number.
final _onValue = Move<Pose Function(double t)>(
  (t, _, at, _) => at(t),
  name: 'on value',
);

/// Holds [Pose] for good: a deliberate jump to it, once the element is cut.
final _hold = Move<Pose>((_, _, pose, _) => pose, name: 'hold');

/// Unwinds a turn and a size with the route as it closes: from where they are at the route's
/// number [from] to none at 0. A turn goes to the nearest whole turn, so it never spins back.
final _unwind = Move<double>((t, start, from, _) {
  final share = from <= 0 ? 0.0 : _clamp(t / from);
  final Pose pose = {};
  final turn = start.pose['rotateY'];
  if (turn != null) {
    final whole = (turn / 360).roundToDouble() * 360;
    pose['rotateY'] = whole + (turn - whole) * share;
  }
  final scale = start.pose['scale'];
  if (scale != null) pose['scale'] = 1 + (scale - 1) * share;
  return pose;
}, name: 'unwind');

/// Adds [by] degrees to the turn at once, from where it is: a deliberate jump.
final _turnedBy = Move<double>(
  (_, start, by, _) => {'rotateY': (start.pose['rotateY'] ?? 0) + by},
  name: 'turned by',
);

/// Parameters for [_glide].
final class _GlideParams {
  /// Degrees per second the finger let go at.
  final double speed;

  /// The finger's own angle as it let go, which the turn may lag a little behind.
  final double from;

  const _GlideParams(this.speed, this.from);
}

/// How fast a let-go spin slows, per second.
const _glideDrag = 3.2;

/// How quickly a turn that lags behind the finger catches up after it lets go, in ms.
const _catchUpMs = 60.0;

/// Spins on from the finger's angle at [_GlideParams.speed], slowing as a real turntable does, and
/// stops once it is slower than two degrees a second. A turn that lagged behind the finger
/// catches up on the way, so where it stops depends on the finger alone.
final _glide = Move<_GlideParams>((t, start, params, _) {
  final lag = (start.pose['rotateY'] ?? params.from) - params.from;
  final v = params.speed;
  final spun = v.abs() <= 2 ? 0.0 : 1000 * math.log(v.abs() / 2) / _glideDrag;
  final end = math.max(spun, 12 * _catchUpMs);
  // It lands where it stops and holds there 1 ms.
  if (t >= end + 1) return null;
  final at = math.min(t, end);
  final u = at / _catchUpMs;
  final s = math.min(at, spun) / 1000;
  final catchUp = at >= end ? 0.0 : lag * math.exp(-u) * (1 + u);
  return {
    'rotateY':
        params.from +
        catchUp +
        v * (1 - math.exp(-_glideDrag * s)) / _glideDrag,
  };
}, name: 'glide');

double _clamp(double t) => t < 0 ? 0 : (t > 1 ? 1 : t);

/// [t] from [from] to [to] as a share from 0 to 1, clamped.
double _span(double t, double from, double to) =>
    _clamp((t - from) / (to - from));

double _smooth(double u) => u * u * (3 - 2 * u);

/// How much of the snow fades while a product page is open.
const _snowThins = 0.6;

/// How far into the route each toy left on the shelf starts to sink after the one before it, and
/// how much of the route its sinking takes.
const _sinkStagger = 0.06;
const _sinkSpan = 0.5;

/// A toy left on the shelf, [share] of the way from standing to sunk into the shelf.
Pose _sinking(double share) => {
  'y': standing['y']! + (sunk['y']! - standing['y']!) * share,
  'scale': standing['scale']! + (sunk['scale']! - standing['scale']!) * share,
};

/// The product page's motion, on the page route's number: 0 on the shop front, 1 with the page
/// open, and every number between as the route plays, is swiped back by hand, or reverses. Each
/// pose is a function of that number alone, so the page opens, closes and turns round mid-way
/// with no jump, and a swipe moves everything under the finger.
///
/// The nodes:
/// - `shelf sink`: above the turning shelf; the shelf sinks and draws back.
/// - `turntable`, `carrier`, `turn`, `grow`: the turntable in front of the shelf, the
///   carrier that brings the toy to it (its pose at 0 is the toy's place on the shelf), the
///   turn the finger gives it, and its size. `turn` holds the turntable and the carrier.
/// - `panel`, `top bar`, `masthead`: the shop's panel, its top bar and the masthead behind the
///   shelf, which make way.
/// - `sheet`, `back`: the product sheet, which rises, and the back button.
/// - `header name`, `header price`, `header subtitle`: the sheet's header, which shrinks as
///   the sheet scrolls up under it.
/// - `flyer name`, `flyer price`: the name and price flying from the card to the header, and
///   `card name`, `card price` on the card they leave.
/// - `dots flight`: the colour dots while Flutter's `Hero` flies them, spun by the route.
/// - `dim`, `snow`: the veil that dims the shelf and the sky behind the toy, which darkens, and
///   the snow over them, which thins.
/// - [shelved]: each toy's own place on the shelf, in the shelf's order. The toys left on it sink
///   into it as the page opens, as the topic chips sink the toys they hide, one after another in
///   the same order, and rise again as it closes.
///
/// The inputs:
/// - `route(t)`: the route's number.
/// - `open(dx, dy, dz, turn, scale, drop)`: a page opens; the toy stands `dx`, `dy`, `dz`
///   from the turntable, turned by `turn` degrees; `scale` is its size on the turntable and
///   `drop` how far below its place the sheet starts, in px.
/// - `fly()` and `aim(nameDx, nameDy, priceDx, priceDy, nameFrom, priceFrom, nameTo, priceTo)`:
///   the name and price leave the card; once the page is laid out, they aim at the header, starting
///   at the card's size of them (`nameFrom` and `priceFrom` of the header's) and ending at the
///   header's own scale (`nameTo`, `priceTo`). As the page starts to close they aim again, at the
///   header as it shows then, shrunk or not.
/// - `absorb(by)`: the 360 tour stops and hands its turn of `by` degrees to `turn`, in one frame.
/// - `close()`: the page closes: the turn and the size unwind with the route.
/// - `reset()`: the page is gone: the header's shrink settles back, unseen, for the next page.
/// - `drag(to)`, `release(speed)`, `face(to)`: the finger turns the toy to `to` degrees,
///   lets go at `speed` degrees a second, or a feature turns it to `to`.
/// - `size(scale)`: a size was chosen.
/// - `others(which)`: the page opens on the toy at [shelved]'s index `which`: the others sink.
/// - `shrink(s)`: how far the header has shrunk, 0 to 1; it springs after it, overshooting a
///   little.
MotionInputs productWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  List<String> shelved = const [],
}) {
  final engine = scene.engine;
  final route = engine.value(0);
  // The flights trail the route a little, as on a stiff spring that does not ring.
  final flight = engine.smooth(route, stiffness: 320, damping: 36);
  final shrink = engine.value(0);
  final shrunk = engine.smooth(shrink, stiffness: 300, damping: 15);

  Element<N> on(String name, [Pose rest = const {}]) =>
      engine.element(scene.node(name), rest);

  final sink = on('shelf sink');
  final turntable = on('turntable');
  final carrier = on('carrier');
  final turn = on('turn');
  final grow = on('grow');
  final panel = on('panel');
  final topBar = on('top bar');
  final masthead = on('masthead');
  final sheet = on('sheet');
  final back = on('back');
  final headerName = on('header name');
  final headerPrice = on('header price');
  final subtitle = on('header subtitle');
  // Their opacity is the 'shown' lane's alone, which hides them on the shop front.
  final flyerName = on('flyer name', const {});
  final flyerPrice = on('flyer price', const {});
  final dots = on('dots flight');
  final dim = on('dim');
  final snow = on('snow');
  final places = [for (final name in shelved) on(name)];
  final cards = <N, Element<N>>{};
  List<Element<N>> flown = const [];
  // Where the finger last turned the toy to.
  var dragged = 0.0;
  var drop = 900.0;

  void run(Element<N> element, Pose Function(double t) at, {String? lane}) =>
      element.run(_onValue, at, lane: lane, time: route);

  if (calm) {
    run(turntable, (double t) => {'opacity': _span(t, 0.4, 1)});
    run(panel, (double t) => {'opacity': 1 - t});
    run(topBar, (double t) => {'opacity': 1 - t});
    run(masthead, (double t) => {'opacity': 1 - t});
    run(back, (double t) => {'opacity': t});
    run(dim, (double t) => {'opacity': t});
    run(snow, (double t) => {'opacity': 1 - _snowThins * t});
  } else {
    run(sink, (double t) {
      final e = _smooth(t);
      return {'y': shelfSinkY * e, 'z': shelfSinkZ * e};
    });
    run(turntable, (double t) {
      final e = _smooth(_span(t, 0.15, 0.85));
      return {'y': -0.3 * (1 - e), 'scale': 0.5 + 0.5 * e, 'opacity': e};
    });
    run(panel, (double t) {
      final e = _smooth(_span(t, 0, 0.8));
      return {'y': 48 * e, 'opacity': 1 - e};
    });
    run(topBar, (double t) {
      final e = _smooth(_span(t, 0, 0.5));
      return {'y': -14 * e, 'opacity': 1 - e};
    });
    run(masthead, (double t) {
      final e = _smooth(_span(t, 0, 0.45));
      return {'y': -28 * e, 'opacity': 1 - e};
    });
    run(dim, (double t) => {'opacity': _smooth(_span(t, 0.1, 0.9))});
    run(snow, (double t) {
      final e = _smooth(_span(t, 0.1, 0.9));
      return {'opacity': 1 - _snowThins * e};
    });
    run(back, (double t) {
      final e = _smooth(_span(t, 0.45, 1));
      return {'x': -20 * (1 - e), 'opacity': e};
    });
    run(dots, (double t) => {'rotate': 360 * Eases.cubicInOut(t)});
  }
  run(
    sheet,
    (double t) => calm ? {'opacity': t} : {'y': drop * (1 - Eases.cubicOut(t))},
  );

  // The name and price fly from the card to the header on the flight's number. Each flyer fades
  // in over its first few hundredths as the card's own text fades out, and hands over to the
  // header's own text over its last few, so the swap is a crossfade of one picture.
  double leaving(double f) => _smooth(_span(f, 0, 0.03));
  double landed(double f) => _smooth(_span(f, 0.97, 1));
  if (calm) {
    for (final element in [headerName, headerPrice]) {
      run(element, (double t) => {'opacity': t}, lane: 'flight');
    }
  } else {
    for (final element in [headerName, headerPrice]) {
      element.run(
        _onValue,
        (double f) => {'opacity': landed(f)},
        lane: 'flight',
        time: flight,
      );
    }
    for (final flyer in [flyerName, flyerPrice]) {
      flyer.run(
        _onValue,
        (double f) => {'opacity': leaving(f) * (1 - landed(f))},
        lane: 'shown',
        time: flight,
      );
    }
  }

  // The header shrinks as the sheet scrolls up under it, on a spring that rings a little.
  headerName.run(
    _onValue,
    (double t) => {'scale': 1 - headerNameShrink * t},
    lane: 'shrink',
    time: shrunk,
  );
  headerPrice.run(
    _onValue,
    (double t) => {'scale': 1 - headerPriceShrink * t},
    lane: 'shrink',
    time: shrunk,
  );
  subtitle.run(
    _onValue,
    (double t) => {'opacity': _clamp(1 - 1.6 * t), 'y': -6 * t},
    time: shrunk,
  );

  Element<N> cardElement(N node) =>
      cards.putIfAbsent(node, () => engine.element(node, const {}));

  return {
    'route': (double t) => route.set(t),
    'others': (double which) {
      final open = which.round();
      var k = 0;
      for (final (i, place) in places.indexed) {
        if (i == open) {
          run(place, (double _) => standing);
          continue;
        }
        final start = k++ * _sinkStagger;
        run(
          place,
          (double t) =>
              _sinking(calm ? t : _smooth(_span(t, start, start + _sinkSpan))),
        );
      }
    },
    'open':
        (
          double dx,
          double dy,
          double dz,
          double turned,
          double scale,
          double sheetDrop,
        ) {
          drop = sheetDrop;
          dragged = 0;
          // The toy is hung on the carrier now, from its place on the shelf: a jump of the carrier
          // that shows none. The sheet is still out of sight below. The last page's turn unwound
          // to a whole turn on the route, and would wind up again with it: it holds none instead,
          // a jump of whole turns that shows none.
          carrier.cut();
          sheet.cut();
          turn
            ..cut()
            ..run(_hold, const {'rotateY': 0.0});
          run(
            sheet,
            (double t) =>
                calm ? {'opacity': t} : {'y': drop * (1 - Eases.cubicOut(t))},
          );
          run(grow, (double t) => {'scale': 1 + (scale - 1) * _smooth(t)});
          if (calm) {
            // The toy fades from its place and back in on the turntable; it moves while unseen.
            run(carrier, (double t) {
              if (t < 0.5) {
                return {
                  'x': dx,
                  'y': dy,
                  'z': dz,
                  'rotateY': turned,
                  'opacity': 1 - 2 * t,
                };
              }
              return {
                'x': 0,
                'y': 0,
                'z': 0,
                'rotateY': 0,
                'opacity': 2 * t - 1,
              };
            }, lane: 'hop');
            return;
          }
          // It hops up off the shelf and over onto the turntable, turning once on the way.
          run(carrier, (double t) {
            final e = Eases.cubicInOut(t);
            final rest = 1 - e;
            return {
              'x': dx * rest,
              'y': dy * rest + 0.9 * math.sin(math.pi * e),
              'z': dz * rest,
              'rotateY': turned * rest - 360 * e,
            };
          }, lane: 'hop');
        },
    'fly': () {
      if (calm) return;
      final leaving = [
        cardElement(scene.node('card name')),
        cardElement(scene.node('card price')),
      ];
      // A card that flew before keeps its text from now on.
      for (final element in flown) {
        if (!leaving.contains(element)) {
          element.run(_hold, const {'opacity': 1.0}, lane: 'flight');
        }
      }
      flown = leaving;
      for (final element in leaving) {
        element.run(
          _onValue,
          (double f) => {'opacity': 1 - _smooth(_span(f, 0, 0.03))},
          lane: 'flight',
          time: flight,
        );
      }
    },
    'aim':
        (
          double nameDx,
          double nameDy,
          double priceDx,
          double priceDy,
          double nameFrom,
          double priceFrom,
          double nameTo,
          double priceTo,
        ) {
          if (calm) return;
          for (final (flyer, dx, dy, lift, from, to) in [
            (flyerName, nameDx, nameDy, 60.0, nameFrom, nameTo),
            (flyerPrice, priceDx, priceDy, 90.0, priceFrom, priceTo),
          ]) {
            flyer.run(
              _onValue,
              (double t) {
                final e = _clamp(t);
                return {
                  'x': dx * e,
                  'y': dy * e - lift * math.sin(math.pi * e),
                  'scale': from + (to - from) * e,
                };
              },
              lane: 'flight',
              time: flight,
            );
          }
        },
    'absorb': (double by) {
      if (by == 0) return;
      turn
        ..cut()
        ..run(_turnedBy, by);
    },
    'close': () {
      final from = route.current;
      for (final element in [turn, grow]) {
        element.run(_unwind, from, time: route);
      }
    },
    'drag': (double to) {
      dragged = to;
      turn.run(
        springTo,
        SpringToParams(to: {'rotateY': to}, stiffness: 700, damping: 52),
      );
    },
    'release': (double speed) => turn.run(_glide, _GlideParams(speed, dragged)),
    'face': (double to) => turn.run(
      springTo,
      SpringToParams(to: {'rotateY': to}, stiffness: 120, damping: 17),
    ),
    'size': (double scale) => grow.run(
      springTo,
      SpringToParams(to: {'scale': scale}, stiffness: 260, damping: 15),
    ),
    'shrink': (double s) => shrink.set(s),
    'reset': () => shrink.set(0),
  };
}
