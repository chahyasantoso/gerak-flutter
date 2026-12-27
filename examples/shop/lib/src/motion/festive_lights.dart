import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'specks.dart';

/// How many colours of bulbs the tree has: `bulbs 0` and on.
const lightGroups = 4;

/// One round of the lights' chase, in ms: each colour brightens in turn.
const chaseMs = 2400.0;

/// How many toy slots the shelf has, each with three presents after it.
const _presentSlots = 5;

/// The presents on the shelf, as tool/blender/shelf.py names them.
final presentNames = [
  for (var i = 0; i < _presentSlots; i++)
    for (final kind in ['under', 'big', 'small']) 'present $i $kind',
];

/// The tree's tiers, from the bottom: how far each reaches out at its hem, and how high the hem is.
const treeTiers = [
  (1.08, 0.26),
  (0.9, 0.62),
  (0.72, 0.94),
  (0.53, 1.22),
  (0.34, 1.48),
];

/// The tree's lights, for `dart run gerak_flutter:check`: see [festiveLightsWith].
MotionInputs festiveLights<N>(MotionScene<N> scene) => festiveLightsWith(scene);

/// The Christmas tree, its lights and star, and the presents round it. `bulbs 0` to `bulbs 3` are
/// the bulbs of one colour each, whose `glow` (1 = as made) the scene's writer turns into how
/// strongly they shine; `star` is the star on top; `tree` is the whole tree, from the foot of its
/// trunk; the presents are named as [presentNames] says.
///
/// The bulbs twinkle in a chase, one colour after another, and the star turns slowly and glints.
/// The inputs:
/// - `cheer()`: every bulb and the star flash bright and settle back, as when a toy is picked.
/// - `shake()`: the tree is tapped. It shakes, and snow falls off its branches as specks; the
///   lights chase round three times, bright; the star spins; the presents hop, one after another
///   round the shelf.
///
/// With [calm] (reduced motion) the lights shine steadily and the star stands still; `cheer` does
/// nothing, and `shake` only flashes the lights. The chase and the star's slow turn and glint run
/// on [time] when given, else on the clock.
MotionInputs festiveLightsWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  Signal? time,
}) {
  final engine = scene.engine;
  final bulbs = [
    for (var i = 0; i < lightGroups; i++)
      engine.element(scene.node('bulbs $i'), const {'glow': 1})
        ..lane('cheer', mode: LaneMode.add, order: 1),
  ];
  final star = engine.element(scene.node('star'), const {
    'rotateY': 0,
    'glow': 1,
  })..lane('cheer', mode: LaneMode.add, order: 1);

  final tree = engine.element(scene.node('tree'), const {
    'rotate': 0,
    'rotateX': 0,
  });
  final presents = [
    for (final name in presentNames)
      engine.element(scene.node(name), const {'y': 0, 'rotateY': 0}),
  ];
  star.lane('spin', mode: LaneMode.add, order: 2);
  final random = seeded(5);
  var spun = 0.0;

  if (!calm) {
    for (final (i, bulb) in bulbs.indexed) {
      bulb.run(
        oscillate,
        OscillateParams(
          by: const {'glow': 0.75},
          ms: chaseMs,
          phase: i / lightGroups,
        ),
        time: time,
      );
    }
    star.run(
      loop(easeTo, ms: 9000),
      const EaseToParams(to: {'rotateY': 360}, ms: 9000, ease: Eases.linear),
      time: time,
    );
    star.run(
      oscillate,
      const OscillateParams(by: {'glow': 0.5}, ms: 1700),
      lane: 'cheer',
      time: time,
    );
  }

  void flash(double at) {
    for (final (i, bulb) in [...bulbs, star].indexed) {
      bulb.run(
        kick,
        const KickParams(speed: {'glow': 14}, stiffness: 120, damping: 9),
        lane: 'cheer',
        at: at + i * 40,
      );
    }
  }

  void shake() {
    final at = engine.time().current;
    if (calm) {
      flash(at);
      return;
    }
    tree.run(
      kick,
      KickParams(
        speed: {'rotate': 70 + random() * 30, 'rotateX': -(40 + random() * 30)},
        rest: const {'rotate': 0, 'rotateX': 0},
        stiffness: 110,
        damping: 9,
      ),
    );
    // The lights chase round three times, a colour at a time.
    for (var round = 0; round < 3; round++) {
      for (final (i, bulb) in bulbs.indexed) {
        bulb.run(
          kick,
          const KickParams(speed: {'glow': 18}, stiffness: 140, damping: 11),
          lane: 'cheer',
          at: at + (round * lightGroups + i) * 110,
        );
      }
    }
    star.run(
      kick,
      const KickParams(speed: {'glow': 16}, stiffness: 90, damping: 8),
      lane: 'cheer',
      at: at,
    );
    spun += 720;
    star.run(
      easeTo,
      EaseToParams(to: {'rotateY': spun}, ms: 1400, ease: Eases.cubicOut),
      lane: 'spin',
    );
    // The presents hop in turn, round the shelf.
    for (final (i, present) in presents.indexed) {
      final hop = at + 180 + i * 45;
      present.run(
        keyframes,
        KeyframesParams(
          stops: [
            Keyframe(at: 0, to: const {'y': 0}),
            Keyframe(
              at: 170,
              to: {
                'y': 0.1 + random() * 0.08,
                'rotateY': (random() - 0.5) * 30,
              },
              ease: Eases.quadOut,
            ),
            Keyframe(
              at: 340,
              to: const {'y': 0, 'rotateY': 0},
              ease: Eases.quadIn,
            ),
          ],
        ),
        at: hop,
      );
    }
    // Snow falls off the branches' hems, all the way round, as the tree turns with the stand. The
    // tree hides what is inside or behind it, so each lump starts at a hem's edge and is thrown out
    // far enough to clear the wider tier below.
    for (var i = 0; i < 30; i++) {
      final (reach, height) = treeTiers[i % treeTiers.length];
      final angle = random() * 2 * math.pi;
      final out = reach + 0.02 + random() * 0.05;
      final speed = 0.4 + random() * 0.2;
      throwSpeck(
        scene,
        'tree',
        SpeckKind.snow,
        DriftParams(
          vx: math.cos(angle) * speed,
          vy: 0.15 + random() * 0.2,
          vz: math.sin(angle) * speed,
          gravity: 2.6,
          ms: 650 + random() * 350,
          fadeFrom: 0.7,
        ),
        dx: math.cos(angle) * out,
        dy: height + 0.05,
        dz: math.sin(angle) * out,
        at: at + 60 + random() * 260,
      );
    }
  }

  return {
    'shake': shake,
    'cheer': () {
      if (calm) return;
      flash(engine.time().current);
    },
  };
}
