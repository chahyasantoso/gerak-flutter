import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../motion/scene_stage.dart';
import 'palette.dart';
import 'parts/scenery.dart';
import 'parts/stickman.dart';

/// The 960 x 540 frame, laid out as on the web: the first scene, the wipe, the second scene over
/// it, the stickman above both so he crosses the wipe, his dust, and the curtain on top.
class SceneFrame extends StatelessWidget {
  static const size = Size(960, 540);

  /// Where the hip stands on the ground, in frame px, before the rig moves it.
  static const hipTop = 340.0;

  /// The second scene grows from here, near the portal.
  static const scene2Origin = Offset(560, 250);

  const SceneFrame({super.key});

  @override
  Widget build(BuildContext context) {
    final parts = context.read<SceneStage>().parts;
    return SizedBox.fromSize(
      size: size,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            NightGrid(parts: parts),
            Positioned(
              left: 530,
              top: 220,
              width: 60,
              height: 60,
              child: Moved(
                node: parts.wipe,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Palette.amber, Palette.rose, Palette.dusk],
                      stops: [0, 0.65, 1],
                    ),
                  ),
                ),
              ),
            ),
            Moved(
              node: parts.scene2,
              alignment: Alignment(
                scene2Origin.dx / size.width * 2 - 1,
                scene2Origin.dy / size.height * 2 - 1,
              ),
              child: GoldenHorizon(parts: parts),
            ),
            Positioned(
              left: -RigBox.hip.dx,
              top: hipTop - RigBox.hip.dy,
              width: RigBox.size.width,
              height: RigBox.size.height,
              child: Stickman(parts: parts.man),
            ),
            for (final speck in parts.dust)
              Positioned(
                left: -4,
                top: groundTop - 4,
                width: 8,
                height: 8,
                child: Moved(
                  node: speck,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Palette.gold,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            Moved(
              node: parts.curtain,
              alignment: Alignment.centerLeft,
              child: const ColoredBox(color: Palette.grid),
            ),
          ],
        ),
      ),
    );
  }
}
