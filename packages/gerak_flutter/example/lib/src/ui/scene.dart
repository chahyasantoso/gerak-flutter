import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../motion/jar_stage.dart';
import 'parts/cookie_face.dart';
import 'parts/glass.dart';
import 'parts/lid.dart';
import 'scene_geometry.dart';

/// The jar, its lid, every cookie on stage and the crumbs' canvas.
class Scene extends StatelessWidget {
  const Scene({super.key});

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<JarStage>();
    return SizedBox.fromSize(
      size: SceneGeometry.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            rect: SceneGeometry.jar,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Positioned.fill(child: Glass()),
                Positioned.fromRect(
                  rect: SceneGeometry.lid,
                  child: Moved(
                    node: stage.lidNode,
                    alignment: Alignment.bottomLeft,
                    child: const Lid(),
                  ),
                ),
              ],
            ),
          ),
          for (final actor in stage.shown)
            Positioned.fromRect(
              key: ValueKey(actor.cookie.id),
              rect: SceneGeometry.cookieBox,
              child: Moved(
                node: actor.node,
                child: CookieFace(flavour: actor.cookie.flavour),
              ),
            ),
          Positioned.fill(
            child: GerakCanvas(
              writer: stage.crumbs,
              origin: SceneGeometry.baseAlignment,
            ),
          ),
        ],
      ),
    );
  }
}
