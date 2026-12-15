import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:gerak_scene/gerak_scene.dart' show pointOnPlane;
import 'package:provider/provider.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../motion/arm_stage.dart';
import '../state/arm_controller.dart';

/// The camera: in front of the arm's plane, a little above the shoulder.
PerspectiveCamera armCamera() => PerspectiveCamera(
  position: vm.Vector3(0, 2.1, -8.6),
  target: vm.Vector3(0, 1.4, 0),
);

/// The point in the arm's plane under [tap] in a view of [size] seen through [camera]: x along the
/// arm at rest and y up, from the shoulder at [planeOrigin]. Null when the plane is not under it.
({double x, double y})? planePointAt(
  Camera camera,
  Offset tap,
  Size size,
  vm.Vector3 planeOrigin,
) {
  final hit = pointOnPlane(
    camera,
    tap,
    size,
    origin: planeOrigin,
    normal: vm.Vector3(0, 0, 1),
  );
  if (hit == null) return null;
  return (x: hit.x - planeOrigin.x, y: hit.y - planeOrigin.y);
}

/// Draws the stage's scene once it has loaded. A tap sends the ball to the tapped point.
class ArmView extends StatelessWidget {
  const ArmView({super.key});

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<ArmStage>();
    if (!stage.loaded) return const SizedBox.expand();
    final camera = armCamera();
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        key: const ValueKey<String>('scene'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          final at = planePointAt(
            camera,
            details.localPosition,
            constraints.biggest,
            stage.plane.position,
          );
          if (at != null) context.read<ArmController>().reachTo(at.x, at.y);
        },
        child: SceneView(stage.scene, camera: camera),
      ),
    );
  }
}
