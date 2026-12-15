import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart' show Node, Scene;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import 'src/motion/arm_stage.dart';
import 'src/state/arm_controller.dart';
import 'src/ui/arm_page.dart';
import 'src/ui/palette.dart';

/// Wires the demo: the gerak stage with its flutter_scene scene and arm model, the controller
/// over it, and the page. The controller starts loading as soon as it is made.
class ArmApp extends StatelessWidget {
  /// The engine's clock; a [FrameClock] on a stopwatch when null.
  final Clock? clock;

  /// Readies the 3D engine; flutter_scene's own when null.
  final Future<void> Function()? initialize;

  /// Reads the arm model; the app's asset when null.
  final Future<Node> Function()? loadModel;

  /// The 3D scene to draw into; a new one when null. Tests pass one with pacing off.
  final Scene? scene;

  const ArmApp({
    super.key,
    this.clock,
    this.initialize,
    this.loadModel,
    this.scene,
  });

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => ArmStage(
          clock: clock ?? FrameClock(),
          initialize: initialize,
          loadModel: loadModel,
          scene: scene,
        ),
      ),
      ChangeNotifierProvider(
        lazy: false,
        create: (context) =>
            ArmController(motion: context.read<ArmStage>())..start(),
      ),
    ],
    child: WidgetsApp(
      title: 'Reach',
      color: Palette.night,
      debugShowCheckedModeBanner: false,
      builder: (context, _) => const ArmPage(),
    ),
  );
}
