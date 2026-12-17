import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../models/present_model.dart';
import '../motion/present_stage.dart';
import '../motion/shop_stage.dart';

/// The twin's camera: it looks at the present from the same height above as the shelf's camera
/// does, from as far as makes it [twinPx] wide in its [twinView] px view.
PerspectiveCamera twinCamera() {
  const fovY = 30 * math.pi / 180;
  final distance = presentWidth * twinView / (twinPx * 2 * math.tan(fovY / 2));
  final target = vm.Vector3(0, presentMiddle, 0);
  final direction = vm.Vector3(0, 0.2, -1)..normalize();
  return PerspectiveCamera(
    position: target + direction * distance,
    target: target,
    fovRadiansY: fovY,
  );
}

/// The present's twin flying into the sack, in a see-through 3D view of its own over every page.
/// Shown only while a present flies.
class PresentLayer extends StatelessWidget {
  const PresentLayer({super.key});

  @override
  Widget build(BuildContext context) {
    final present = context.read<ShopStage>().present;
    return ValueListenableBuilder<Offset?>(
      valueListenable: present.flight,
      builder: (context, at, _) {
        final scene = present.twinScene;
        if (at == null || scene == null) return const SizedBox.shrink();
        final dpr = math.min(MediaQuery.devicePixelRatioOf(context), 1.75);
        return IgnorePointer(
          child: Stack(
            children: [
              Positioned(
                left: at.dx - twinView / 2,
                top: at.dy - twinView / 2,
                width: twinView,
                height: twinView,
                child: Moved(
                  node: present.flyer,
                  child: RepaintBoundary(
                    child: SceneView(
                      scene,
                      camera: twinCamera(),
                      pixelRatio: dpr,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
