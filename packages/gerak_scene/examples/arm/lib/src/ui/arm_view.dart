import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:provider/provider.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../motion/arm_stage.dart';

/// The camera: in front of the arm's plane, a little above the shoulder.
PerspectiveCamera armCamera() => PerspectiveCamera(
  position: vm.Vector3(0, 2.1, -8.6),
  target: vm.Vector3(0, 1.4, 0),
);

/// Draws the stage's scene once it has loaded.
class ArmView extends StatelessWidget {
  const ArmView({super.key});

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<ArmStage>();
    if (!stage.loaded) return const SizedBox.expand();
    return SceneView(stage.scene, camera: armCamera());
  }
}
