import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'idle.dart';

import 'specks.dart';

/// How long the robot's routine takes, in ms.
const robotMarchMs = 5400.0;

/// How far the robot's hand is from its shoulder, along the arm.
const _armLength = 0.345;

/// The robot's routine, for `dart run gerak_flutter:check`: see [robotMarchWith].
MotionInputs robotMarch<N>(MotionScene<N> scene) => robotMarchWith(scene);

/// The Wind-up Robot does its routine, moving as clockwork does: in steps, with stops between.
/// Its key winds in clicks, then runs down as it goes. It looks left and right, marches round on
/// the spot, crouches and jumps, and lands with a squash. Then a snowflake falls, and it reaches up
/// and catches it.
///
/// Nodes: 'robot' (the whole model, which jumps and turns), 'robot body', 'robot head',
/// 'robot armL', 'robot armR', 'robot legL', 'robot legR' and 'robot key', and a speck of snow
/// that falls to 'robot armR'.
///
/// The input:
/// - `play()`: the routine. It does nothing while one runs.
///
/// - `idle(on)`: 1 while the toy is at the front of the shelf, where it idles; 0 when it leaves.
///
/// With [calm] (reduced motion) it only winds its key a little and nods. The idle runs on [time]
/// when given, else on the clock.
MotionInputs robotMarchWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  Signal? time,
}) {
  final engine = scene.engine;
  final robot = engine.element(scene.node('robot'), const {
    'y': 0,
    'rotateY': 0,
    'scaleY': 1,
  });
  final body = engine.element(scene.node('robot body'), const {
    'y': 0,
    'rotate': 0,
  });
  final head = engine.element(scene.node('robot head'), const {
    'rotateY': 0,
    'rotateX': 0,
  });
  final key = engine.element(scene.node('robot key'), const {'rotate': 0});
  Element<N> limb(String name) => engine.element(
    scene.node('robot $name'),
    const {'rotate': 0, 'rotateX': 0},
  );
  final armL = limb('armL'), armR = limb('armR');
  final legL = limb('legL'), legR = limb('legR');
  var busyUntil = -1.0;
  var turned = 0.0;
  var wound = 0.0;
  // At the front it idles: it looks about, its arms sway and it hums up and down.
  final idle = calm
      ? (bool _) {}
      : idleOn(engine, [
          (head, const OscillateParams(by: {'rotateY': 12}, ms: 4200)),
          (armL, const OscillateParams(by: {'rotate': -4}, ms: 2400)),
          (
            armR,
            const OscillateParams(by: {'rotate': 4}, ms: 2400, phase: 0.5),
          ),
          (body, const OscillateParams(by: {'y': 0.006}, ms: 1200)),
        ], time: time);

  void routine() {
    final now = engine.time().current;
    if (now < busyUntil) return;
    if (calm) {
      busyUntil = now + 1000;
      wound -= 180;
      key.run(
        stepped(keyframes, fps: 10),
        KeyframesParams(
          stops: [
            Keyframe(at: 500, to: {'rotate': wound}),
          ],
        ),
      );
      head.run(
        keyframes,
        const KeyframesParams(
          stops: [
            Keyframe(at: 500, to: {'rotateX': 0}),
            Keyframe(at: 750, to: {'rotateX': 12}),
            Keyframe(at: 1000, to: {'rotateX': 0}),
          ],
          smooth: SmoothEnd.rest,
        ),
      );
      return;
    }
    busyUntil = now + robotMarchMs;

    // The key winds a turn and a half in clicks, and runs down as the robot marches.
    final windFrom = wound;
    wound -= 540;
    key.run(
      stepped(keyframes, fps: 12),
      KeyframesParams(
        stops: [
          Keyframe(at: 700, to: {'rotate': wound}),
          Keyframe(at: 3300, to: {'rotate': windFrom}),
        ],
      ),
    );
    wound = windFrom;

    // It looks left, then right, then ahead, in quick turns with holds between.
    head.run(
      keyframes,
      KeyframesParams(
        stops: [
          const Keyframe(at: 700, to: {'rotateY': 0}),
          Keyframe(at: 900, to: const {'rotateY': 40}, ease: Eases.cubicInOut),
          const Keyframe(at: 1200, to: {'rotateY': 40}),
          Keyframe(
            at: 1450,
            to: const {'rotateY': -40},
            ease: Eases.cubicInOut,
          ),
          const Keyframe(at: 1750, to: {'rotateY': -40}),
          Keyframe(at: 1900, to: const {'rotateY': 0}, ease: Eases.cubicInOut),
          // Then up at its hand as it catches the snowflake.
          const Keyframe(at: 4200, to: {'rotateX': 0}),
          Keyframe(
            at: 4500,
            to: const {'rotateX': -18},
            ease: Eases.cubicInOut,
          ),
          const Keyframe(at: 4900, to: {'rotateX': -18}),
          Keyframe(at: 5300, to: const {'rotateX': 0}, ease: Eases.cubicInOut),
        ],
      ),
    );

    // It marches round on the spot: legs and arms swing in turn, the body bobs and sways.
    const marchFrom = 1900.0, marchTo = 3300.0, step = 233.0;
    final steps = ((marchTo - marchFrom) / step).floor();
    List<Keyframe> swing(String key, double by, {bool other = false}) => [
      Keyframe(at: marchFrom, to: {key: 0}),
      for (var i = 1; i < steps; i++)
        Keyframe(
          at: marchFrom + i * step,
          to: {key: (i.isOdd != other) ? by : -by},
          ease: Eases.sineInOut,
        ),
      Keyframe(at: marchTo, to: {key: 0}, ease: Eases.sineInOut),
    ];
    legL.run(keyframes, KeyframesParams(stops: swing('rotateX', 24)));
    legR.run(
      keyframes,
      KeyframesParams(stops: swing('rotateX', 24, other: true)),
    );
    armL.run(
      keyframes,
      KeyframesParams(stops: swing('rotateX', 20, other: true)),
    );
    armR.run(keyframes, KeyframesParams(stops: swing('rotateX', 20)));
    body.run(
      keyframes,
      KeyframesParams(
        stops: [
          ...[
            for (final stop in swing('rotate', 5))
              Keyframe(at: stop.at, to: stop.to, ease: stop.ease),
          ],
          // It crouches, and straightens as it jumps.
          const Keyframe(at: 3300, to: {'y': 0}),
          Keyframe(at: 3450, to: const {'y': -0.05}, ease: Eases.quadOut),
          Keyframe(at: 3550, to: const {'y': 0}, ease: Eases.quadIn),
        ],
      ),
    );
    // A whole turn round to its left, seen from the front.
    turned -= 360;
    robot.run(
      keyframes,
      KeyframesParams(
        stops: [
          const Keyframe(at: marchFrom, to: {}),
          Keyframe(at: marchTo, to: {'rotateY': turned}, ease: Eases.sineInOut),
          // The jump, and the squash as it lands.
          const Keyframe(at: 3450, to: {'y': 0}),
          Keyframe(at: 3700, to: const {'y': 0.32}, ease: Eases.quadOut),
          Keyframe(at: 3950, to: const {'y': 0}, ease: Eases.quadIn),
          Keyframe(at: 4030, to: const {'scaleY': 0.86}, ease: Eases.quadOut),
          Keyframe(at: 4200, to: const {'scaleY': 1}, ease: Eases.backOut),
        ],
      ),
    );
    // Arms out as it jumps, then the right one reaches up for the snowflake.
    armL.run(
      keyframes,
      KeyframesParams(
        stops: [
          const Keyframe(at: 3300, to: {'rotate': 0}),
          Keyframe(at: 3500, to: const {'rotate': -35}, ease: Eases.quadOut),
          Keyframe(at: 3950, to: const {'rotate': 0}, ease: Eases.quadInOut),
        ],
      ),
      lane: 'reach',
    );
    armR.run(
      keyframes,
      KeyframesParams(
        stops: [
          const Keyframe(at: 3300, to: {'rotate': 0}),
          Keyframe(at: 3500, to: const {'rotate': 35}, ease: Eases.quadOut),
          Keyframe(at: 3950, to: const {'rotate': 0}, ease: Eases.quadInOut),
          Keyframe(at: 4500, to: const {'rotate': 150}, ease: Eases.cubicInOut),
          const Keyframe(at: 4900, to: {'rotate': 150}),
          Keyframe(at: 5300, to: const {'rotate': 0}, ease: Eases.cubicInOut),
        ],
      ),
      lane: 'reach',
    );
    // The snowflake falls to where the raised hand will be.
    throwSpeck(
      scene,
      'robot armR',
      SpeckKind.flake,
      const DriftParams(vy: -1.1, ms: 640, fadeFrom: 0.88),
      dx: _armLength * 0.5,
      dy: _armLength * 0.866 + 0.7,
      at: now + 3900,
    );
  }

  for (final limb in [armL, armR]) {
    limb.lane('reach', mode: LaneMode.add, order: 1);
  }
  return {'play': routine, 'idle': (double on) => idle(on > 0.5)};
}
