import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'src/domain/helix_geometry.dart';
import 'src/motion/helix_motion.dart';
import 'src/motion/helix_stage.dart';
import 'src/motion/tour_stage.dart';
import 'src/state/card_shape.dart';
import 'src/state/helix_controller.dart';
import 'src/ui/card_layer.dart';
import 'src/ui/helix_page.dart';
import 'src/ui/palette.dart';
import 'src/ui/parts/card_face.dart';

/// Wires the demo: the helix's shape, the item builder, the two gerak stages, the controller over
/// both, and the page.
class HelixApp extends StatelessWidget {
  /// The engines' clock; a [FrameClock] on a stopwatch when null.
  final Clock? clock;

  /// How many items the list has.
  final int count;

  /// Builds item [index]; [CardFace], a Material card, by default.
  final HelixItemBuilder? itemBuilder;

  /// How the cards start out drawn; the Flat and Curved switch changes it.
  final CardShape shape;

  const HelixApp({
    super.key,
    this.clock,
    this.count = 40,
    this.itemBuilder,
    this.shape = CardShape.curved,
  });

  static Widget _card(BuildContext context, int index) =>
      CardFace(index: index);

  @override
  Widget build(BuildContext context) {
    final clock = this.clock ?? FrameClock();
    const geometry = HelixGeometry();
    return MultiProvider(
      providers: [
        Provider.value(value: geometry),
        Provider<HelixItemBuilder>.value(value: itemBuilder ?? _card),
        ChangeNotifierProvider(create: (_) => CardShapeChoice(shape)),
        ChangeNotifierProvider(
          create: (_) =>
              HelixStage(clock: clock, geometry: geometry, count: count),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              TourStage(clock: clock, geometry: geometry, count: count),
        ),
        ChangeNotifierProvider(
          create: (context) => HelixController(
            motion: MotionGroup([
              context.read<HelixStage>(),
              context.read<TourStage>(),
            ]),
            count: count,
          ),
        ),
      ],
      child: MaterialApp(
        title: 'Helix',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorSchemeSeed: Palette.card(0),
          scaffoldBackgroundColor: Palette.night,
        ),
        home: const Scaffold(body: SafeArea(child: HelixPage())),
      ),
    );
  }
}
