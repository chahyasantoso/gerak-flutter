import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:gerak_scene/gerak_scene.dart' show pointOnPlane;
import 'package:provider/provider.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../motion/arm_stage.dart';
import '../state/arm_controller.dart';

/// The box in the arm's plane that the arm and the ball can be drawn in, in the model's units from
/// the shoulder: the bones reach 4.2 to the fingertip and the ball adds its radius, and nothing goes
/// below the floor the ball is kept above.
const armLeft = -4.5;
const armRight = 4.5;
const armBottom = -2.0;
const armTop = 4.5;

/// The room kept clear of the arm at each edge of the view, in logical px: the title and the
/// buttons sit above and below it.
const armMarginX = 16.0;
const armMarginY = 100.0;

/// The camera for a view of [size]: in front of the arm's plane and a little above, looking at the
/// middle of the arm's box around [shoulder], and just far enough back that the whole box fits
/// between the margins, whatever the window's shape.
PerspectiveCamera armCamera(Size size, vm.Vector3 shoulder) {
  const fov = 45 * math.pi / 180;
  final halfTan = math.tan(fov / 2);
  final halfHeight = math.max(size.height / 2, 1.0);
  final roomY = math.max(halfHeight - armMarginY, 40.0);
  final roomX = math.max(size.width / 2 - armMarginX, 40.0);
  // At distance d, a unit spans halfHeight / (d * halfTan) px; fit both half extents.
  const halfY = (armTop - armBottom) / 2;
  const halfX = (armRight - armLeft) / 2;
  final fit = math.max(halfY / roomY, halfX / roomX);
  // A little more, since the camera looks down on the plane at a slight slant.
  final distance = 1.04 * fit * halfHeight / halfTan;
  final middle =
      shoulder +
      vm.Vector3((armLeft + armRight) / 2, (armTop + armBottom) / 2, 0);
  final back = vm.Vector3(0, 0.08, -1)..normalize();
  return PerspectiveCamera(
    position: middle + back * distance,
    target: middle,
    fovRadiansY: fov,
  );
}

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
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final camera = armCamera(size, stage.plane.position);
        return GestureDetector(
          key: const ValueKey<String>('scene'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final at = planePointAt(
              camera,
              details.localPosition,
              size,
              stage.plane.position,
            );
            if (at != null) context.read<ArmController>().reachTo(at.x, at.y);
          },
          child: SceneView(stage.scene, camera: camera),
        );
      },
    );
  }
}
