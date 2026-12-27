import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

/// When each beat of a present's flight starts, in ms from the tap on "Add to sack".
const presentLandMs = 380.0;
const presentLidMs = 560.0;
const presentLidLandMs = 740.0;
const presentBowMs = 740.0;
const presentCrouchMs = 1000.0;
const presentHopMs = 1150.0;
const presentFlightMs = 600.0;

/// When the present drops into the sack, in ms from the tap.
const presentInSackMs = presentHopMs + presentFlightMs;

/// How small the toy gets to fit in its present.
const packedScale = 0.28;

/// How high the present starts above the turntable, and how high its lid hovers over the box
/// before it lands, in scene units.
const presentDropFrom = 1.6;
const lidHover = 0.32;

/// How high the present hops off the turntable before it flies, in scene units.
const presentHop = 0.15;

double _clamp(double t) => t < 0 ? 0 : (t > 1 ? 1 : t);

double _span(double t, double from, double to) =>
    _clamp((t - from) / (to - from));

double _smooth(double u) => u * u * (3 - 2 * u);

double _cubicInOut(double u) =>
    u < 0.5 ? 4 * u * u * u : 1 - math.pow(-2 * u + 2, 3) / 2;

double _backOut(double u, double over) {
  final v = u - 1;
  return 1 + (over + 1) * v * v * v + over * v * v;
}

/// A squash that rings out after a landing at [at] ms: how far below 1 a height is pressed. It
/// presses in from nothing, springs back past it and settles.
double _squash(double t, double at, double depth, double period) {
  if (t < at) return 0;
  final s = t - at;
  return depth * 1.6 * math.exp(-s / period) * math.sin(s / (period / 2));
}

/// How long the present and its twin take to hand over, in ms: a crossfade of two frames, at
/// the same place and size, which shows nothing.
const _handOverMs = 34.0;

/// How long each part's beat lasts before its run lets go of it, in ms.
const _presentEndMs = presentHopMs + _handOverMs + 2;
const _packEndMs = presentHopMs + _handOverMs + 500;
const _flyerEndMs = presentInSackMs + 2;

/// The present in the 3D scene: drops from above onto the turntable, lands with a squash,
/// crouches and hops, and is gone as its twin above the page takes over.
final _present = Move<void>((t, _, _, _) {
  if (t >= _presentEndMs) return null;
  final fall = _span(t, 0, presentLandMs);
  final landed = _squash(t, presentLandMs, 0.22, 90);
  final crouch = _smooth(_span(t, presentCrouchMs, presentCrouchMs + 100));
  final spring = _smooth(_span(t, presentCrouchMs + 100, presentHopMs));
  final squash = landed + 0.15 * crouch * (1 - spring) - 0.12 * spring;
  return {
    'y': presentDropFrom * (1 - fall * fall) + presentHop * spring,
    'scaleY': 1 - squash,
    'scaleX': 1 + squash / 2,
    'scaleZ': 1 + squash / 2,
    'opacity': 1 - _span(t, presentHopMs, presentHopMs + _handOverMs),
  };
}, name: 'present');

/// The lid: hovers tilted over the box as it falls, drops onto it and squashes.
final _lid = Move<void>((t, _, _, _) {
  if (t >= _presentEndMs) return null;
  final down = _span(t, presentLidMs, presentLidLandMs);
  final drop = down * down;
  final squash = _squash(t, presentLidLandMs, 0.3, 70);
  return {
    'y': lidHover * (1 - drop),
    'rotate': 14 * (1 - drop),
    'scaleY': 1 - squash,
    'scaleX': 1 + squash / 2,
    'scaleZ': 1 + squash / 2,
  };
}, name: 'lid');

/// The bow pops up out of nothing once the lid is on, overshooting.
final _bow = Move<void>((t, _, _, _) {
  if (t >= _presentEndMs) return null;
  final u = _span(t, presentBowMs, presentBowMs + 260);
  return {'scale': u <= 0 ? 0.001 : _backOut(u, 3)};
}, name: 'bow');

/// The toy: shrinks as the box falls round it, so the box lands round it, and once the present
/// has gone from round it grows back on the turntable, overshooting a little.
final _pack = Move<void>((t, _, _, _) {
  if (t >= _packEndMs) return null;
  // It grows once the present is gone from round it.
  if (t >= presentHopMs + _handOverMs) {
    final u = _span(t, presentHopMs + _handOverMs, _packEndMs - 1);
    return {'scale': packedScale + (1 - packedScale) * _backOut(u, 1.6)};
  }
  final shrink = _cubicInOut(_span(t, 0, 300));
  return {'scale': 1 - (1 - packedScale) * shrink};
}, name: 'pack');

/// Parameters for the flyer, the present's twin above the page.
typedef _Flight = ({double dx, double dy, double from, double to});

/// The present's twin above the page: takes over where the present hopped, and flies on an arc
/// [_Flight.dx], [_Flight.dy] px to the sack, from [_Flight.from] of its size to [_Flight.to].
final _flyer = Move<_Flight>((t, _, f, _) {
  if (t >= _flyerEndMs) return null;
  if (t < presentHopMs) return {'opacity': 0};
  final u = _span(t, presentHopMs, presentInSackMs);
  final e = _cubicInOut(u);
  // It bows upwards on its way: a lift that peaks early, and low, as the sack stands near the top
  // of the screen and a higher one would take the present off it.
  final lift = 36 * math.sin(math.pi * math.pow(e, 0.8));
  final gone = _smooth(_span(t, presentInSackMs - 90, presentInSackMs));
  return {
    'x': f.dx * e,
    'y': f.dy * e - lift,
    // It drops into the sack's mouth, shrinking on into it as it fades.
    'scale': (f.from + (f.to - f.from) * e) * (1 - 0.5 * gone),
    'rotate': -18 * math.sin(2 * math.pi * e),
    'opacity': _span(t, presentHopMs, presentHopMs + _handOverMs) * (1 - gone),
  };
}, name: 'flyer');

/// The twin turns once round as it flies.
final _spin = Move<void>((t, _, _, _) {
  if (t >= _flyerEndMs) return null;
  final e = _smooth(_span(t, presentHopMs, presentInSackMs));
  return {'rotateY': -360 * e};
}, name: 'spin');

/// "Add to sack": the toy is wrapped as a present in its colour, and the present flies into the
/// sack.
///
/// 1. The open present drops onto the turntable round the toy, which shrinks into it.
/// 2. The lid lands on it with a squash, and the bow pops up.
/// 3. It crouches and hops, and its twin above the page flies on an arc into the sack; the toy
///    grows back on the turntable.
///
/// The present in the 3D scene sits behind the page, so the flight is its twin's, in a see-through
/// 3D view of its own over the page, which takes over in the frame the present is gone.
///
/// The nodes:
/// - `present`, `lid`, `bow`: the present in the 3D scene, its lid and the bow on it.
/// - `pack`: the toy on the turntable, which shrinks into the present.
/// - `present flyer`: the twin's view above the page, which flies, in px.
/// - `present spin`: the twin in its view, which turns.
///
/// The input `drop(dx, dy, from, to)` starts it all: the twin flies `dx`, `dy` px from where the
/// present hopped to the sack, from `from` of its size to `to`.
MotionInputs presentWith<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  Element<N> on(String name, [Pose rest = const {}]) =>
      engine.element(scene.node(name), rest);

  final present = on('present', const {'opacity': 0});
  final lid = on('lid');
  final bow = on('bow');
  final pack = on('pack');
  final flyer = on('present flyer', const {'opacity': 0});
  final spin = on('present spin');

  return {
    'drop': (double dx, double dy, double from, double to) {
      // A present still on its way is caught up: the new one starts from the top.
      for (final element in [present, lid, bow, pack, flyer, spin]) {
        element.cut();
      }
      present.run(_present, null);
      lid.run(_lid, null);
      bow.run(_bow, null);
      pack.run(_pack, null);
      flyer.run(_flyer, (dx: dx, dy: dy, from: from, to: to));
      spin.run(_spin, null);
    },
  };
}
