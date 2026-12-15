import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';

MotionInputs motion<N>(MotionScene<N> scene) {
  final box = scene.engine.element(scene.node('box'), {'x': 0.0});
  return {
    'go': (double to) => box.run(springTo, SpringToParams(to: {'x': to})),
  };
}

MotionInputs jumpy<N>(MotionScene<N> scene) {
  final box = scene.engine.element(scene.node('box'), {'x': 0.0});
  return {
    'go': (double to) =>
        box.run(Move<Object?>((t, s, p, w) => {'x': t < 200 ? 0 : to}), null),
  };
}
