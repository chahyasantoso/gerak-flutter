import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart' show Scene;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import 'src/motion/blocks_stage.dart';
import 'src/state/blocks_controller.dart';
import 'src/ui/blocks_page.dart';
import 'src/ui/palette.dart';

/// Wires the demo: the gerak stage with its flutter_scene scene, the controller over it, and the
/// page. The controller starts loading the scene as soon as it is made.
class BlocksApp extends StatelessWidget {
  /// The engine's clock; a [FrameClock] on a stopwatch when null.
  final Clock? clock;

  /// Readies the 3D engine; flutter_scene's own when null.
  final Future<void> Function()? initialize;

  /// The 3D scene to draw into; a new one when null. Tests pass one with pacing off.
  final Scene? scene;

  const BlocksApp({super.key, this.clock, this.initialize, this.scene});

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) =>
            BlocksStage(
              clock: clock ?? FrameClock(),
              initialize: initialize,
              scene: scene,
            ),
      ),
      ChangeNotifierProvider(
        lazy: false,
        create: (context) =>
            BlocksController(motion: context.read<BlocksStage>())..start(),
      ),
    ],
    child: WidgetsApp(
      title: 'Blocks',
      color: Palette.night,
      debugShowCheckedModeBanner: false,
      builder: (context, _) => const BlocksPage(),
    ),
  );
}
