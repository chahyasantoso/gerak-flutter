import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

/// How many colours of bulbs the tree has: `bulbs 0` and on.
const lightGroups = 4;

/// One round of the lights' chase, in ms: each colour brightens in turn.
const chaseMs = 2400.0;

/// The tree's lights, for `dart run gerak_flutter:check`: see [festiveLightsWith].
MotionInputs festiveLights<N>(MotionScene<N> scene) => festiveLightsWith(scene);

/// The Christmas tree's lights and star. `bulbs 0` to `bulbs 3` are the bulbs of one colour each,
/// whose `glow` (1 = as made) the scene's writer turns into how strongly they shine; `star` is
/// the star on top.
///
/// The bulbs twinkle in a chase, one colour after another, and the star turns slowly and glints.
/// The input:
/// - `cheer()`: every bulb and the star flash bright and settle back, as when a toy is picked.
///
/// With [calm] (reduced motion) the lights shine steadily and the star stands still; `cheer` does
/// nothing.
MotionInputs festiveLightsWith<N>(MotionScene<N> scene, {bool calm = false}) {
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

  if (!calm) {
    for (final (i, bulb) in bulbs.indexed) {
      bulb.run(
        oscillate,
        OscillateParams(
          by: const {'glow': 0.75},
          ms: chaseMs,
          phase: i / lightGroups,
        ),
      );
    }
    star.run(
      loop(easeTo, ms: 9000),
      const EaseToParams(to: {'rotateY': 360}, ms: 9000, ease: Eases.linear),
    );
    star.run(
      oscillate,
      const OscillateParams(by: {'glow': 0.5}, ms: 1700),
      lane: 'cheer',
    );
  }

  return {
    'cheer': () {
      if (calm) return;
      final at = engine.time().current;
      for (final (i, bulb) in [...bulbs, star].indexed) {
        bulb.run(
          kick,
          const KickParams(speed: {'glow': 14}, stiffness: 120, damping: 9),
          lane: 'cheer',
          at: at + i * 40,
        );
      }
    },
  };
}
