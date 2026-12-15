import 'dart:math' as math;

import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak/moves.dart';

import '../domain/scene_script.dart';
import 'scene_parts.dart';
import 'stickman_moves.dart';

/// The leap trail and the ribbon, read once.
final MotionPath leapTrailPath = path(Script.leapTrail);
final MotionPath ribbonPath = path(Script.ribbon);

/// Where the stickman lands, on the far side of the portal.
const double landX = 560;

/// Schedules one cycle on [engine], whose clock starts at scene time 0: the same beats and timings
/// as the web scene. Under the curtain at the end, every part goes back to how it starts, so the
/// loop joins up with no jump.
void buildCycle(Engine<Object> engine, SceneParts parts) {
  final b = _Builder(engine);

  // The first scene's words and portal come in; the portal then breathes.
  final label1 = b.el(parts.label1, {'y': 12, 'opacity': 0})
    ..to({'y': 0, 'opacity': 1}, 360, Eases.quadOut, at: 100);
  final caption1 = b.el(parts.caption1, {'y': 18, 'opacity': 0})
    ..to({'y': 0, 'opacity': 1}, 420, Eases.cubicOut, at: 180);
  final portal = b.el(parts.portal, {'scale': 0.2, 'opacity': 0})
    ..to({'scale': 1, 'opacity': 1}, 500, Eases.backOut, at: 200);
  portal.element.run(portalPulse, null, lane: 'pulse', at: 700);

  final man = _Man(b, parts.man);

  // Beat 1: he walks in, every limb on the walk lane over the main one.
  man.rig.to({'x': 245}, Script.crouchMs, Eases.linear, at: 0);
  man.walk();

  // Beat 2: the walk hands back over 150 ms as he crouches, ready to spring.
  const crouch = Script.crouchMs;
  man.releaseWalk(at: crouch);
  man.rig.to(
    {'y': 12, 'scaleX': 1.14, 'scaleY': 0.82},
    260,
    Eases.quadOut,
    at: crouch,
  );
  man.pose(
    const {
      'torso': 26,
      'head': -14,
      'frontThigh': -34,
      'frontShin': 62,
      'backThigh': -22,
      'backShin': 54,
      'frontUpperArm': 46,
      'backUpperArm': 38,
      'scarf': 16,
    },
    260,
    Eases.quadOut,
    at: crouch,
  );

  // Beat 3: the leap, an arc through the portal with a full flip, the trail drawing behind him.
  const leap = Script.leapMs;
  final trail = b.el(parts.leapTrail, {'draw': 0, 'opacity': 0})
    ..to({'opacity': 1}, 120, Eases.linear, at: leap)
    ..to({'draw': 1}, 780, Eases.cubicOut, at: leap);
  man.rig.element.run(
    arc,
    const ArcParams(to: {'x': landX, 'y': 0}, ms: 860, height: 175),
    at: leap,
  );
  man.rig
    ..to({'scaleX': 0.88, 'scaleY': 1.15}, 160, Eases.quadOut, at: leap)
    ..to({'scaleX': 1, 'scaleY': 1}, 240, Eases.quadInOut, at: leap + 560)
    ..to({'rotate': 360}, 700, Eases.cubicInOut, at: leap + 80);
  // Tucked for the flip.
  man.pose(
    const {
      'torso': 18,
      'frontThigh': -58,
      'frontShin': 88,
      'backThigh': -48,
      'backShin': 82,
      'frontUpperArm': -120,
      'backUpperArm': -110,
      'scarf': -38,
    },
    220,
    Eases.linear,
    at: leap,
  );

  // At the top of the leap the portal wipes open into the second scene.
  const wipeAt = Script.wipeMs;
  final wipe = b.el(parts.wipe, {'scale': 0, 'opacity': 0})
    ..to({'opacity': 1}, 80, Eases.linear, at: wipeAt)
    ..to({'scale': 26}, 560, Eases.expoInOut, at: wipeAt)
    ..to({'opacity': 0}, 240, Eases.linear, at: wipeAt + 420);
  final scene2 = b.el(parts.scene2, {'scale': 0.92, 'opacity': 0})
    ..to({'opacity': 1, 'scale': 1}, 460, Eases.cubicOut, at: wipeAt + 160);
  final sun = b.el(parts.sun, {'y': 50, 'scale': 0.7, 'opacity': 0})
    ..spring({'y': 0, 'scale': 1}, 130, 15, at: wipeAt + 240)
    ..to({'opacity': 1}, 300, Eases.linear, at: wipeAt + 240);
  final label2 = b.el(parts.label2, {'y': 12, 'opacity': 0})
    ..to({'y': 0, 'opacity': 1}, 340, Eases.quadOut, at: wipeAt + 300);
  final caption2 = b.el(parts.caption2, {'y': 18, 'opacity': 0})
    ..to({'y': 0, 'opacity': 1}, 400, Eases.cubicOut, at: wipeAt + 380);

  // Beat 4: he lands with a squash on its own lane, the limbs spring out of the tuck, and dust
  // puffs up either side.
  const land = Script.landMs;
  man.rig.element.run(
    kick,
    const KickParams(
      speed: {'y': 150, 'scaleY': -1.3, 'scaleX': 1.0},
      stiffness: 280,
      damping: 14,
    ),
    lane: 'impact',
    at: land,
  );
  man.springPose(const {'torso': 0, 'head': 0}, 190, 16, at: land);
  man.springPose(
    const {'frontThigh': -10, 'frontShin': 10, 'backThigh': 10, 'backShin': 0},
    210,
    17,
    at: land,
  );
  man.springPose(
    const {'backUpperArm': 16, 'backForearm': -12},
    180,
    15,
    at: land,
  );
  man.springPose(const {'scarf': 8}, 140, 12, at: land);

  final random = seeded(42);
  final dust = [
    for (final (i, node) in parts.dust.indexed)
      b.el(node, {'x': landX, 'y': 0, 'scale': 1, 'opacity': 0})
        ..to({'opacity': 0.9}, 60, Eases.linear, at: land)
        ..arc(
          {'x': landX + (i.isEven ? -1 : 1) * (28 + random() * 55), 'y': 4},
          460,
          18 + random() * 26,
          at: land,
        )
        ..to({'scale': 0, 'opacity': 0}, 340, Eases.quadIn, at: land + 140),
  ];

  // Beat 5: he waves, and a comet traces the ribbon across the sky.
  const wave = Script.waveMs;
  man.front.upperArm.to(
    {'rotate': -145},
    320,
    backEase(amount: 1.2, direction: EaseDirection.outward),
    at: wave,
  );
  man.front.forearm.element.run(
    waveForearm,
    null,
    lane: 'wave',
    at: wave + 280,
  );

  const trace = Script.traceMs;
  final ribbon = b.el(parts.ribbon, {'draw': 0, 'opacity': 0})
    ..to({'opacity': 1}, 120, Eases.linear, at: trace)
    ..to({'draw': 1}, 1450, Eases.cubicInOut, at: trace);
  final start = ribbonPath.sample(0);
  final comet =
      b.el(parts.comet, {
          'x': start.x,
          'y': start.y,
          'rotate': start.heading,
          'opacity': 0,
        })
        ..to({'opacity': 1}, 100, Eases.linear, at: trace)
        ..to({'opacity': 0}, 220, Eases.linear, at: trace + 1350);
  comet.element.run(
    along,
    AlongParams(
      path: ribbonPath,
      ms: 1450,
      ease: Eases.cubicInOut,
      rotate: true,
    ),
    at: trace,
  );

  // Beat 6: the curtain sweeps across. Under it, everything goes back to how the cycle starts: the
  // second scene and the stickman out of sight, the first scene's words and portal hidden. Then
  // the curtain fades away over the bare first scene, as at scene time 0.
  b.el(parts.curtain, {'scaleX': 0, 'opacity': 1})
    ..to({'scaleX': 1}, 760, Eases.sineInOut, at: Script.curtainMs)
    ..to(
      {'opacity': 0},
      Script.cycleMs - Script.revealMs - 40,
      Eases.quadIn,
      at: Script.revealMs,
    )
    // Once it has faded out, it folds back to no width and turns opaque again, as it starts.
    ..to({'scaleX': 0}, 1, Eases.linear, at: Script.cycleMs - 30)
    ..to({'opacity': 1}, 1, Eases.linear, at: Script.cycleMs - 15);
  for (final part in [
    label1,
    caption1,
    portal,
    trail,
    wipe,
    scene2,
    sun,
    label2,
    caption2,
    ribbon,
    comet,
    ...man.all,
    ...dust,
  ]) {
    part.hide(at: Script.coveredMs);
  }
}

/// An element with short ways to run the moves the cycle uses most.
final class _Part {
  final GerakElement<Object> element;

  _Part(this.element);

  /// Eases to [pose] over [ms] from [at].
  void to(Pose pose, double ms, Ease ease, {required double at}) => element.run(
    easeTo,
    EaseToParams(to: pose, ms: ms, ease: ease),
    at: at,
  );

  /// Springs to [pose] from [at].
  void spring(
    Pose pose,
    double stiffness,
    double damping, {
    required double at,
  }) => element.run(
    springTo,
    SpringToParams(to: pose, stiffness: stiffness, damping: damping),
    at: at,
  );

  /// Arcs to [pose] over [ms], [height] px above the straight line, from [at].
  void arc(Pose pose, double ms, double height, {required double at}) =>
      element.run(
        _arcMove,
        ArcParams(to: pose, ms: ms, height: height),
        at: at,
      );

  /// Turns it out of sight at once, on a lane above every other, under the curtain.
  void hide({required double at}) {
    element.lane('hide', mode: LaneMode.replace, order: 10);
    element.run(
      easeTo,
      EaseToParams(to: const {'opacity': 0}, ms: 1, ease: Eases.linear),
      lane: 'hide',
      at: at,
    );
  }
}

final _arcMove = arc;

/// Makes the cycle's elements, each starting at its rest pose.
final class _Builder {
  final Engine<Object> engine;

  _Builder(this.engine);

  _Part el(GerakNode node, Pose rest) => _Part(engine.element(node, rest));
}

/// One side's arm.
typedef _Arm = ({_Part upperArm, _Part forearm});

/// The stickman's elements, and the poses and walk that move many of them at once.
final class _Man {
  final _Part rig;
  final Map<String, _Part> _limbs;
  final _Arm front;

  factory _Man(_Builder b, StickmanParts parts) {
    final rig = b.el(parts.rig, {
      'x': -50,
      'y': 0,
      'rotate': 0,
      'scaleX': 1,
      'scaleY': 1,
    });
    final limbs = {
      'torso': b.el(parts.torso, {'rotate': 0}),
      'head': b.el(parts.head, {'rotate': 0}),
      'scarf': b.el(parts.scarf, {'rotate': 0}),
      'frontThigh': b.el(parts.frontThigh, {'rotate': 0}),
      'frontShin': b.el(parts.frontShin, {'rotate': 0}),
      'backThigh': b.el(parts.backThigh, {'rotate': 0}),
      'backShin': b.el(parts.backShin, {'rotate': 0}),
      'frontUpperArm': b.el(parts.frontUpperArm, {'rotate': 0}),
      'frontForearm': b.el(parts.frontForearm, {'rotate': 0}),
      'backUpperArm': b.el(parts.backUpperArm, {'rotate': 0}),
      'backForearm': b.el(parts.backForearm, {'rotate': 0}),
    };
    return _Man._(rig, limbs);
  }

  _Man._(this.rig, this._limbs)
    : front = (
        upperArm: _limbs['frontUpperArm']!,
        forearm: _limbs['frontForearm']!,
      ) {
    for (final part in all) {
      part.element.lane('walk', mode: LaneMode.replace, order: 1);
    }
  }

  List<_Part> get all => [rig, ..._limbs.values];

  /// Starts the walk cycle on every part's walk lane, from scene time 0.
  void walk() {
    const front = (phase: 0.0);
    const back = (phase: math.pi);
    void on<P>(String limb, Move<P> move, P params) =>
        _limbs[limb]!.element.run(move, params, lane: 'walk', at: 0);
    rig.element.run(walkHipBob, null, lane: 'walk', at: 0);
    on('torso', walkTorso, null);
    on('scarf', walkScarf, null);
    on('frontThigh', walkThigh, front);
    on('frontShin', walkShin, front);
    on('backThigh', walkThigh, back);
    on('backShin', walkShin, back);
    on('frontUpperArm', walkArm, front);
    on('frontForearm', walkForearm, front);
    on('backUpperArm', walkArm, back);
    on('backForearm', walkForearm, back);
  }

  /// Hands every part back from the walk to its main lane over 150 ms.
  void releaseWalk({required double at}) {
    for (final part in all) {
      part.element.release('walk', ms: 150, at: at);
    }
  }

  /// Eases each limb named in [rotations] to its rotation.
  void pose(
    Map<String, double> rotations,
    double ms,
    Ease ease, {
    required double at,
  }) {
    for (final MapEntry(key: limb, value: rotate) in rotations.entries) {
      _limbs[limb]!.to({'rotate': rotate}, ms, ease, at: at);
    }
  }

  /// Springs each limb named in [rotations] to its rotation.
  void springPose(
    Map<String, double> rotations,
    double stiffness,
    double damping, {
    required double at,
  }) {
    for (final MapEntry(key: limb, value: rotate) in rotations.entries) {
      _limbs[limb]!.spring({'rotate': rotate}, stiffness, damping, at: at);
    }
  }
}
