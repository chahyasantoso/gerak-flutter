import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import '../domain/catalogue.dart';
import 'shelf_layout.dart';

/// The words on the shop's masthead.
const signText = 'Toy Box';

/// How many letters the masthead has, spaces left out: one node each, `sign 0` and on.
final int signLetters = signText.replaceAll(' ', '').length;

/// How high a toy starts above the shelf before it drops on.
const dropHeight = 2.6;

/// Where a toy the filter hides goes: into the plate it stands on, too small to come out under the
/// shelf, which is only 0.34 deep. Out of sight there, it is not drawn, and costs a frame nothing:
/// its `visible` goes a little past 0, so it is gone just before the toy comes to rest.
const Pose sunk = {PoseKey.y: -0.25, PoseKey.scale: 0.05, 'visible': -0.05};

/// The shelf turned by the time's turn forward, in degrees: forward brings the next slot round
/// to the front, which is a turn the negative way about y.
final _shelfTurn = Move<void>(
  (t, _, _, _) => pose(rotateY: -t),
  name: 'shelfTurn',
);

/// Where a shown toy stands.
const Pose standing = {PoseKey.y: 0, PoseKey.scale: 1, 'visible': 1};

// Each letter waits below the masthead's mask, and rises into place.
const Pose _signAway = {PoseKey.y: 90, PoseKey.opacity: 0};
const Pose _signIn = {PoseKey.y: 0, PoseKey.opacity: 1};

const Pose _hatAway = {
  PoseKey.y: -40,
  PoseKey.rotate: -60,
  PoseKey.opacity: 0,
  PoseKey.scale: 0.5,
};
const Pose _hatOn = {
  PoseKey.y: 0,
  PoseKey.rotate: 0,
  PoseKey.opacity: 1,
  PoseKey.scale: 1,
};

const _shelfTurnSpring = SpringOptions(stiffness: 90, damping: 19);
const _toyDropSpring = SpringOptions(stiffness: 170, damping: 14);
const _hatLandSpring = SpringOptions(stiffness: 220, damping: 11);
const _filterSpring = SpringOptions(stiffness: 190, damping: 21);

/// Damped enough not to swing past its end: a toy that did would show again after it was hidden.
const _hideSpring = SpringOptions(stiffness: 190, damping: 28);
const _filterCalmSpring = SpringOptions(stiffness: 2000, damping: 90);

/// The shop front's motion, for `dart run gerak_flutter:check`: see [shopFrontWith].
MotionInputs shopFront<N>(MotionScene<N> scene) => shopFrontWith(scene);

/// The shop front: the round shelf with a toy per slot (`shelf`, `toy <id>`), the masthead's
/// letters (`sign 0` and on) and the Santa hat on its first letter (`hat`). The inputs:
/// - `open()`: the toys drop onto the shelf one after another, the masthead's letters rise one
///   by one from behind its mask, slowly and without a bounce, and the hat lands on the first
///   letter and wobbles.
/// - `page(page)`: the endless carousel's page, counted from [carouselBase] and fractional while
///   it scrolls; the shelf turns to the toy on it, always forward past hidden slots
///   ([turnAtPage]).
/// - `filter(category, page)`: a [ToyCategory] index, or -1 for all, and the page the carousel
///   goes to for it. Hidden toys sink into the shelf, shown ones rise, and the shelf turns the
///   short way to that page's toy.
///
/// With [calm] (reduced motion) everything starts in place, `open` does nothing and the shelf
/// turns at once.
MotionInputs shopFrontWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  Signal? time,
}) {
  final engine = scene.engine;
  final count = catalogue.length;

  final shelf = engine.element(scene.node('shelf'), const {PoseKey.rotateY: 0});
  final turn = engine.value(0);
  shelf.run(
    _shelfTurn,
    null,
    time: calm ? turn : engine.smooth(turn, spring: _shelfTurnSpring),
  );
  if (!calm) {
    shelf.lane('sway', mode: LaneMode.add, order: 1);
    shelf.run(
      oscillate,
      const OscillateParams(by: {PoseKey.rotateY: -4}, ms: 9000),
      lane: 'sway',
      time: time,
    );
  }

  final toys = [
    for (final toy in catalogue)
      engine.element(
        scene.node('toy ${toy.id}'),
        calm ? standing : const {PoseKey.y: dropHeight, PoseKey.scale: 0.01},
      ),
  ];

  final letters = [
    for (var i = 0; i < signLetters; i++)
      engine.element(scene.node('sign $i'), calm ? _signIn : _signAway),
  ];
  final hat = engine.element(scene.node('hat'), calm ? _hatOn : _hatAway)
    ..lane('wobble', mode: LaneMode.add, order: 1);

  var page = 0.0;
  var shown = [for (var i = 0; i < count; i++) i];
  // Whole turns added to the page's turn, so the shelf keeps its place when the filter changes.
  var laps = 0.0;

  void aim({bool rebase = false}) {
    final at = turnAtPage(page, shown);
    if (rebase) laps = ((turn.current - at) / 360).roundToDouble() * 360;
    turn.set(at + laps, jump: calm);
  }

  return {
    'open': () {
      if (calm) return;
      final now = engine.time().current;
      for (final (i, toy) in toys.indexed) {
        toy.springTo(
          standing,
          spring: _toyDropSpring,
          at: now + stagger(i, count, each: 120),
        );
      }
      for (final (i, letter) in letters.indexed) {
        letter.easeTo(
          _signIn,
          ms: 900,
          ease: Eases.quartOut,
          at: now + 250 + stagger(i, signLetters, each: 80),
        );
      }
      final delay = 250 + stagger(signLetters - 1, signLetters, each: 80) + 600;
      hat
        ..springTo(_hatOn, spring: _hatLandSpring, at: now + delay)
        ..run(
          oscillate,
          const OscillateParams(by: {PoseKey.rotate: 5}, ms: 3000),
          lane: 'wobble',
          time: time,
          at: (time?.current ?? now) + delay + 500,
        );
    },
    'page': (double at) {
      page = at;
      aim();
    },
    'filter': (double category, double at) {
      final index = category.round();
      final only = index < 0 ? null : ToyCategory.values[index];
      shown = [
        for (final (i, toy) in catalogue.indexed)
          if (only == null || toy.category == only) i,
      ];
      final now = engine.time().current;
      for (final (i, toy) in toys.indexed) {
        final stays = shown.contains(i);
        toy.springTo(
          stays ? standing : sunk,
          spring: calm
              ? _filterCalmSpring
              : stays
              ? _filterSpring
              : _hideSpring,
          at: now + (calm ? 0 : stagger(i, count, each: 40)),
        );
      }
      page = at;
      aim(rebase: true);
    },
  };
}
