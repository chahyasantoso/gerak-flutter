import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'idle.dart';

/// How long the spin takes, in ms: the wind-up, the spin and the settle.
const topSpinMs = 4700.0;

const _windMs = 300.0, _spinMs = 3600.0, _settleMs = 800.0;

/// How far it winds back before it spins, in degrees.
const _windBack = 60.0;

/// How many whole turns it spins, from where it was before the wind-up.
const _turns = 8;

/// How far it leans at most as it slows, in degrees, and how far its tip wanders, in scene units.
const _lean = 16.0, _wander = 0.05;

/// How many times its lean goes round as it spins.
const _precessions = 3.0;

/// Parameters for [topSpin]: nothing to set, as the whole spin is one shape.
final class TopSpinParams {
  const TopSpinParams();
}

/// A top's whole spin as one move over 'body''s `rotateY` (the spin), `rotateX` and `rotate`
/// (the lean), and `x` and `z` (where its tip is on the floor), from where it starts:
/// - it winds back a little;
/// - it spins, fast at first and slower and slower, ending a whole number of turns on;
/// - as it slows it leans more, and the lean goes round (it precesses) while the tip runs a small
///   circle on the floor;
/// - it settles upright, its lean wobbling out.
final topSpin = Move<TopSpinParams>((t, start, _, _) {
  if (t > topSpinMs) return null;
  final from = start.pose['rotateY'] ?? 0;
  if (t <= _windMs) {
    final u = t / _windMs;
    return {
      'rotateY': from - _windBack * Eases.sineInOut(u),
      'rotateX': 0,
      'rotate': 0,
      'x': 0,
      'z': 0,
    };
  }
  final s = math.min(t - _windMs, _spinMs) / _spinMs;
  // Its speed falls off evenly to nothing, so the angle eases out as 1 - (1 - s)^2.
  final spin =
      from - _windBack + (_turns * 360 + _windBack) * (1 - (1 - s) * (1 - s));
  // The lean grows as it slows and goes round faster as it does, and the tip's circle closes.
  final round = 2 * math.pi * _precessions * s * s;
  var lean = _lean * s * s;
  final wander = _wander * math.sin(math.pi * s);
  if (t > _windMs + _spinMs) {
    // The settle: the lean wobbles out to nothing as its direction keeps going round.
    final v = (t - _windMs - _spinMs) / _settleMs;
    lean *= (1 - v) * (1 - v) * math.cos(3 * math.pi * v).abs();
  }
  final settle = t > _windMs + _spinMs
      ? 2 * math.pi * 0.6 * (t - _windMs - _spinMs) / _settleMs
      : 0.0;
  return {
    'rotateY': spin,
    'rotateX': lean * math.cos(round + settle),
    'rotate': lean * math.sin(round + settle),
    'x': wander * math.sin(round / _precessions),
    'z': wander * (1 - math.cos(round / _precessions)) * 0.5,
  };
}, name: 'topSpin');

/// The top's spin, for `dart run gerak_flutter:check`: see [topSpinWith].
MotionInputs topSpinMotion<N>(MotionScene<N> scene) => topSpinWith(scene);

/// The Whirl Top spins on its tip: [topSpin] on 'top body'.
///
/// The input:
/// - `play()`: the spin. It does nothing while one runs.
///
/// - `idle(on)`: 1 while the toy is at the front of the shelf, where it idles; 0 when it leaves.
///
/// With [calm] (reduced motion) it only turns once, slowly, upright. The idle runs on [time] when
/// given, else on the clock.
MotionInputs topSpinWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  Signal? time,
}) {
  final engine = scene.engine;
  final body = engine.element(scene.node('top body'), const {
    'rotateY': 0,
    'rotateX': 0,
    'rotate': 0,
    'x': 0,
    'z': 0,
  });
  var busyUntil = -1.0;
  var turned = 0.0;
  // At the front it idles: it rocks round on its tip, a slow small circle.
  final idle = calm
      ? (bool _) {}
      : idleOn(engine, [
          (body, const OscillateParams(by: {'rotate': 2.5}, ms: 3200)),
          (
            body,
            const OscillateParams(by: {'rotateX': 2.5}, ms: 3200, phase: 0.25),
          ),
        ], time: time);

  return {
    'idle': (double on) => idle(on > 0.5),
    'play': () {
      final now = engine.time().current;
      if (now < busyUntil) return;
      if (calm) {
        busyUntil = now + 1500;
        turned += 360;
        body.run(
          easeTo,
          EaseToParams(
            to: {'rotateY': turned},
            ms: 1500,
            ease: Eases.sineInOut,
          ),
        );
        return;
      }
      busyUntil = now + topSpinMs;
      turned += _turns * 360;
      body.run(topSpin, const TopSpinParams());
    },
  };
}
