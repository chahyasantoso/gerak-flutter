import 'dart:math' as math;

import 'package:gerak/gerak.dart' show Signal;
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'idle.dart';

import 'specks.dart';
import 'train_track.dart';

/// How many times round the figure eight a run goes.
const trainLaps = 2;

/// How long the train runs, in ms, after the steam that starts it.
const trainRunMs = 7200.0;

/// How long the steam that starts it lasts, in ms.
const trainStartMs = 450.0;

/// How many puffs of smoke a lap makes.
const _puffsPerLap = 12;

/// The track twice over, so one run makes both laps.
final MotionPath _laps = pathOf([
  for (var lap = 0; lap < trainLaps; lap++) ...trainTrackCubics,
]);

/// The train's run, for `dart run gerak_flutter:check`: see [trainRunWith].
MotionInputs trainRun<N>(MotionScene<N> scene) => trainRunWith(scene);

/// The Figure-Eight Train runs. 'train engine' goes `along` its track twice, slowly at first,
/// fastest in the middle and slowing to a stop where it began, turned along the rails. Smoke puffs
/// from 'train chimney mouth' as specks, more often the faster it goes, and the chimney gives a
/// little squash with each puff.
///
/// The input:
/// - `play()`: three puffs of steam, then the run. It does nothing while the train runs.
///
/// - `idle(on)`: 1 while the toy is at the front of the shelf, where it idles; 0 when it leaves.
///
/// With [calm] (reduced motion) the train only gives one puff, where it stands. The idle runs on
/// [time] when given, else on the clock.
MotionInputs trainRunWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  Signal? time,
}) {
  final engine = scene.engine;
  final train = engine.element(scene.node('train engine'), const {
    'x': 0,
    'y': 0,
    'rotate': 0,
  });
  final chimney = engine.element(scene.node('train chimney'), const {
    'scaleY': 1,
  });
  final random = seeded(11);
  var busyUntil = -1.0;
  // At the front it idles: the engine rocks on its springs and the chimney breathes.
  final idle = calm
      ? (bool _) {}
      : idleOn(engine, [
          (train, const OscillateParams(by: {'rotateX': 1.2}, ms: 1700)),
          (chimney, const OscillateParams(by: {'scaleY': 0.05}, ms: 1100)),
        ], time: time);

  void puff(double at, {double size = 1}) {
    chimney.run(
      kick,
      const KickParams(
        speed: {'scaleY': -3},
        rest: {'scaleY': 1},
        stiffness: 260,
        damping: 12,
      ),
      at: at,
    );
    throwSpeck(
      scene,
      'train chimney mouth',
      SpeckKind.smoke,
      DriftParams(
        vx: (random() - 0.5) * 0.12,
        vy: 0.32 + random() * 0.12 * size,
        vz: (random() - 0.5) * 0.12,
        gravity: -0.1,
        grow: 1.2 * size,
        ms: 1300 + 300 * size,
        fadeFrom: 0.35,
      ),
      at: at,
    );
  }

  return {
    'idle': (double on) => idle(on > 0.5),
    'play': () {
      final now = engine.time().current;
      if (now < busyUntil) return;
      if (calm) {
        busyUntil = now + 600;
        puff(now);
        return;
      }
      busyUntil = now + trainStartMs + trainRunMs;
      for (var i = 0; i < 3; i++) {
        puff(now + i * 150, size: 1.3);
      }
      final start = now + trainStartMs;
      train.run(
        along,
        AlongParams(
          path: _laps,
          ms: trainRunMs,
          ease: Eases.sineInOut,
          rotate: true,
        ),
        at: start,
      );
      // A puff each time the engine has gone another stretch of track: where sineInOut has covered
      // a share p of the way, the run's own time is acos(1 - 2p) / pi of it.
      const puffs = _puffsPerLap * trainLaps;
      for (var i = 1; i < puffs; i++) {
        final share = i / puffs;
        puff(start + trainRunMs * math.acos(1 - 2 * share) / math.pi);
      }
    },
  };
}
