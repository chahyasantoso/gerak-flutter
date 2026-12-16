import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'product_motion.dart';

/// A pose as a function of a value's number.
final _onValue = Move<Pose Function(double t)>(
  (t, _, at, _) => at(t),
  name: 'on value',
);

double _clamp(double t) => t < 0 ? 0 : (t > 1 ? 1 : t);

double _smooth(double u) => u * u * (3 - 2 * u);

/// How far apart a toy is pulled while its Inside section passes through the sheet: 0 as the
/// section comes in, all the way through its middle, and back together as it leaves.
double insideApart(double t) {
  final out = _smooth(_clamp((t - 0.12) / 0.28));
  final back = _smooth(_clamp((t - 0.62) / 0.28));
  return out * (1 - back);
}

/// A toy pulling apart into its parts as its Inside section scrolls past: each part's
/// `explode <part>` node, which sits between the part and its parent, goes to its offset in
/// [exploded] (as `ToyModel.exploded` gives it) times [insideApart] of the section's number.
/// The input `inside(t)` gives that number, 0 to 1, as `ScrollSpan.pass` measures it.
MotionInputs explodeWith<N>(
  MotionScene<N> scene, {
  required Map<String, Pose> exploded,
}) {
  final engine = scene.engine;
  final inside = engine.value(0);
  for (final MapEntry(key: part, value: offset) in exploded.entries) {
    engine.element(scene.node('explode $part'), const {}).run(_onValue, (
      double t,
    ) {
      final apart = insideApart(t);
      return {
        for (final MapEntry(:key, :value) in offset.entries) key: value * apart,
      };
    }, time: inside);
  }
  return {'inside': (double t) => inside.set(t)};
}

/// How many labels a product page pins to its toy.
const labelCount = 3;

/// The labels pinned to a toy's spots: each `label <i>` follows its `spot <i>`, a node that
/// is never drawn, whose pose is where the spot shows on screen and how much it faces the camera.
/// The input `spot(x, y, shown, i, lift)` moves spot `i` (each frame, as the toy turns and comes
/// apart), `lift` px of stem raising its chip clear of the others; `pick(i)` makes label `i` stand out, -1 none.
MotionInputs labelsWith<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  final spots = <({Value x, Value y, Value shown, Value lift})>[];
  final labels = <Element<N>>[];
  for (var i = 0; i < labelCount; i++) {
    final values = (
      x: engine.value(0),
      y: engine.value(0),
      shown: engine.value(0),
      lift: engine.value(0),
    );
    // How much a spot shows springs after what it is given, so a label never blinks. Where it is,
    // and its lift, spring after what they are given, critically damped, so a label that comes
    // into view as the toy spins starts from a speed it already had, and a chip makes way for
    // another without a jump. Its y and its lift take the same spring, so its pin, as far below
    // its y as its lift, stays on its spot.
    final shown = engine.smooth(values.shown, stiffness: 260, damping: 32);
    final lifted = engine.smooth(values.lift, stiffness: 700, damping: 53);
    final placedX = engine.smooth(values.x, stiffness: 700, damping: 53);
    final placedY = engine.smooth(values.y, stiffness: 700, damping: 53);
    spots.add(values);
    final spot = engine.element(scene.node('spot $i'), const {});
    spot
      ..run(_onValue, (double t) => {'x': t}, lane: 'x', time: placedX)
      ..run(_onValue, (double t) => {'y': t}, lane: 'y', time: placedY)
      ..run(_onValue, (double t) => {'lift': t}, lane: 'lift', time: lifted)
      ..run(
        _onValue,
        (double t) => {'opacity': _clamp(t)},
        lane: 'shown',
        time: shown,
      );
    labels.add(
      engine.element(scene.node('label $i'), const {'opacity': 0})..run(
        follow,
        FollowParams(
          target: spot,
          ms: 140,
          props: const ['x', 'y', 'opacity', 'lift'],
        ),
      ),
    );
  }
  return {
    'spot': (double x, double y, double shown, double i, double lift) {
      final index = i.round();
      if (index < 0 || index >= labelCount) return;
      final spot = spots[index];
      spot.x.set(x);
      spot.y.set(y);
      spot.shown.set(shown);
      spot.lift.set(lift);
    },
    'pick': (double i) {
      for (final (index, label) in labels.indexed) {
        label.run(
          springTo,
          SpringToParams(
            to: {'scale': index == i.round() ? 1.15 : 1.0},
            stiffness: 320,
            damping: 18,
          ),
        );
      }
    },
  };
}

/// The product page's whole motion for `gerak_flutter:check` (tool/product.json): the route,
/// the digger's parts pulling apart and the labels.
MotionInputs productChecked<N>(MotionScene<N> scene) => {
  ...productWith(scene),
  ...explodeWith(
    scene,
    exploded: const {
      'tracks': {'y': -0.03},
      'body': {'y': 0.3},
      'boom': {'x': 0.064, 'y': 0.064},
      'stick': {'x': 0.09},
      'bucket': {'x': 0.09},
    },
  ),
  ...labelsWith(scene),
};

/// As [productChecked], with reduced motion.
MotionInputs productCalmChecked<N>(MotionScene<N> scene) =>
    productWith(scene, calm: true);
