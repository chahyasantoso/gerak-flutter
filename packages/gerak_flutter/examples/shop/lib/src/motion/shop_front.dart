import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import '../domain/catalogue.dart';
import 'shelf_layout.dart';

/// The words on the shop's sign.
const signText = 'Toy Box';

/// How many letters the sign has, spaces left out: one node each, `sign 0` and on.
final int signLetters = signText.replaceAll(' ', '').length;

/// How high a toy starts above the shelf before it drops on.
const dropHeight = 2.6;

/// Where a toy the filter hides goes: down inside the shelf, and small.
const Pose sunk = {'y': -1.25, 'scale': 0.35};

/// Where a shown toy stands.
const Pose standing = {'y': 0, 'scale': 1};

const Pose _signAway = {'y': -48, 'rotate': -25, 'opacity': 0, 'scale': 0.6};
const Pose _signIn = {'y': 0, 'rotate': 0, 'opacity': 1, 'scale': 1};

const Pose _hatAway = {'y': -40, 'rotate': -60, 'opacity': 0, 'scale': 0.5};
const Pose _hatOn = {'y': 0, 'rotate': 0, 'opacity': 1, 'scale': 1};

/// A move whose pose is its own time, under the key it is given: run on a value, the key follows
/// the number.
final valueAsPose = Move<String>(
  (t, start, key, world) => {key: t},
  name: 'valueAsPose',
);

/// The shop front's motion, for `dart run gerak_flutter:check`: see [shopFrontWith].
MotionInputs shopFront<N>(MotionScene<N> scene) => shopFrontWith(scene);

/// The shop front: the round shelf with a toy per slot (`shelf`, `toy <id>`), the sign's letters
/// (`sign 0` and on) and the Santa hat on its first letter (`hat`). The inputs:
/// - `open()`: the toys drop onto the shelf one after another, the sign's letters drop in and
///   swing like hanging ornaments, and the hat lands on the first letter and wobbles.
/// - `scroll(share)`: the list's scroll, 0 to 1; the shelf turns to the toy the list shows.
/// - `filter(category)`: a [ToyCategory] index, or -1 for all. Hidden toys sink into the shelf,
///   shown ones rise, and the shelf turns to keep the list's toy at the front.
/// - `pick(index)`: toy [index] hops and spins once.
///
/// With [calm] (reduced motion) everything starts in place, `open` and `pick` do nothing and the
/// shelf turns at once.
MotionInputs shopFrontWith<N>(MotionScene<N> scene, {bool calm = false}) {
  final engine = scene.engine;
  final count = catalogue.length;

  final shelf = engine.element(scene.node('shelf'), const {'rotateY': 0});
  final turn = engine.value(0);
  shelf.run(
    valueAsPose,
    'rotateY',
    time: calm ? turn : engine.smooth(turn, stiffness: 90, damping: 19),
  );
  if (!calm) {
    shelf.lane('sway', mode: LaneMode.add, order: 1);
    shelf.run(
      oscillate,
      const OscillateParams(by: {'rotateY': 4}, ms: 9000),
      lane: 'sway',
    );
  }

  final toys = [
    for (final toy in catalogue)
      engine.element(
        scene.node('toy ${toy.id}'),
        calm ? standing : const {'y': dropHeight, 'scale': 0.01},
      )..lane('hop', mode: LaneMode.add, order: 1),
  ];
  final spins = List.filled(count, 0);

  final letters = [
    for (var i = 0; i < signLetters; i++)
      engine.element(scene.node('sign $i'), calm ? _signIn : _signAway)
        ..lane('swing', mode: LaneMode.add, order: 1),
  ];
  final hat = engine.element(scene.node('hat'), calm ? _hatOn : _hatAway)
    ..lane('wobble', mode: LaneMode.add, order: 1);

  var share = 0.0;
  var shown = [for (var i = 0; i < count; i++) i];

  void aim() => turn.set(frontTurnOf(indexAt(share, shown)), jump: calm);

  return {
    'open': () {
      if (calm) return;
      final now = engine.time().current;
      for (final (i, toy) in toys.indexed) {
        toy.run(
          springTo,
          const SpringToParams(to: standing, stiffness: 170, damping: 14),
          at: now + stagger(i, count, each: 120),
        );
      }
      for (final (i, letter) in letters.indexed) {
        letter
          ..run(
            springTo,
            const SpringToParams(to: _signIn, stiffness: 260, damping: 17),
            at: now + 250 + stagger(i, signLetters, each: 70),
          )
          // Each letter starts swinging from rest, a little after the one before, so they swing
          // out of step without a jump.
          ..run(
            oscillate,
            const OscillateParams(by: {'rotate': 3}, ms: 2600),
            lane: 'swing',
            at: now + 900 + i * 2600 / signLetters,
          );
      }
      final landed = now + 250 + stagger(signLetters - 1, signLetters, each: 70) + 250;
      hat
        ..run(
          springTo,
          const SpringToParams(to: _hatOn, stiffness: 220, damping: 11),
          at: landed,
        )
        ..run(
          oscillate,
          const OscillateParams(by: {'rotate': 5}, ms: 3000),
          lane: 'wobble',
          at: landed + 500,
        );
    },
    'scroll': (double at) {
      share = at;
      aim();
    },
    'filter': (double category) {
      final index = category.round();
      final only = index < 0 ? null : ToyCategory.values[index];
      shown = [
        for (final (i, toy) in catalogue.indexed)
          if (only == null || toy.category == only) i,
      ];
      final now = engine.time().current;
      for (final (i, toy) in toys.indexed) {
        toy.run(
          springTo,
          SpringToParams(
            to: shown.contains(i) ? standing : sunk,
            stiffness: calm ? 2000 : 190,
            damping: calm ? 90 : 21,
          ),
          at: now + (calm ? 0 : stagger(i, count, each: 40)),
        );
      }
      aim();
    },
    'pick': (double index) {
      if (calm) return;
      final i = index.round();
      if (i < 0 || i >= count) return;
      final base = 360.0 * ++spins[i];
      toys[i].run(
        keyframes,
        KeyframesParams(
          stops: [
            Keyframe(
              at: 260,
              to: {'y': 0.6, 'rotateY': base - 180},
              ease: Eases.quadOut,
            ),
            Keyframe(
              at: 560,
              to: {'y': 0, 'rotateY': base},
              ease: Eases.quadIn,
            ),
          ],
        ),
        lane: 'hop',
      );
    },
  };
}
