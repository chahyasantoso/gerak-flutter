import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:provider/provider.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../motion/blocks_stage.dart';

/// The camera: a little above the turntable, looking down at its middle.
PerspectiveCamera blocksCamera() => PerspectiveCamera(
  position: vm.Vector3(0, 3.4, -9),
  target: vm.Vector3(0, 0.3, 0),
);

/// Draws the stage's scene once it has loaded.
class BlocksView extends StatelessWidget {
  const BlocksView({super.key});

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<BlocksStage>();
    if (!stage.loaded) return const SizedBox.expand();
    return SceneView(stage.scene, camera: blocksCamera());
  }
}
