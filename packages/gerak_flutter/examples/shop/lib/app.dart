import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart' show Scene;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import 'src/domain/shop_state.dart';
import 'src/models/shop_models.dart';
import 'src/motion/shop_stage.dart';
import 'src/state/shop_controller.dart';
import 'src/ui/palette.dart';
import 'src/ui/shop_page.dart';
import 'src/ui/sky_painter.dart';
import 'src/ui/sparkle_painter.dart';

/// Wires the shop: the stage with its one engine and its 3D shelf, the controller over it, and
/// the page. The stage starts building the 3D shelf as soon as it is made.
class ShopApp extends StatelessWidget {
  /// The engine's clock; a new [FrameClock] when null. The stage stops it when it is disposed.
  final FrameClock? clock;

  /// Forces reduced motion on or off; the platform's setting when null.
  final bool? reduced;

  /// Readies the 3D engine; flutter_scene's own when null. A test without Flutter GPU passes one
  /// that throws, and the shop runs without its 3D view.
  final Future<void> Function()? initialize;

  /// Makes the 3D scene; a plain one when null. Tests pass one with pacing off.
  final Scene Function()? newScene;

  /// Loads the 3D models; from the app's assets when null. Tests load them up front.
  final Future<ShopModels> Function()? models;

  const ShopApp({
    super.key,
    this.clock,
    this.reduced,
    this.initialize,
    this.newScene,
    this.models,
  });

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Toy Box',
    color: Palette.page,
    debugShowCheckedModeBanner: false,
    textStyle: const TextStyle(color: Palette.ink, fontFamily: 'Roboto'),
    builder: (context, _) {
      final calm = reduced ?? reducedMotion(context);
      return MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ShopStage(
              clock: clock,
              drawSparkle: drawSparkle,
              drawSky: drawSky,
              reduced: calm,
              initialize: initialize,
              newScene: newScene,
              models: models,
            )..load(),
          ),
          ChangeNotifierProvider(
            create: (context) => ShopController(
              motion: context.read<ShopStage>(),
              initial: ShopState(reduced: calm),
            )..start(),
          ),
        ],
        child: const ShopPage(),
      );
    },
  );
}
