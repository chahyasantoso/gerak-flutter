import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'src/domain/helix_geometry.dart';
import 'src/domain/list_geometry.dart';
import 'src/domain/lists_state.dart';
import 'src/motion/cover_stage.dart';
import 'src/motion/helix_stage.dart';
import 'src/motion/list_stage.dart';
import 'src/motion/lists_motion.dart';
import 'src/state/card_shape.dart';
import 'src/state/lists_controller.dart';
import 'src/ui/lists_page.dart';
import 'src/ui/palette.dart';

/// Wires the demo: the shapes, one gerak stage for each section, the controller over the stages
/// that play its effects, and the page.
class ListsApp extends StatelessWidget {
  /// The engines' clock; a [FrameClock] on a stopwatch when null.
  final Clock? clock;

  /// How many items the list starts with.
  final int count;

  const ListsApp({super.key, this.clock, this.count = 12});

  @override
  Widget build(BuildContext context) {
    final clock = this.clock ?? FrameClock();
    const geometry = ListGeometry();
    const helix = HelixGeometry();
    return MultiProvider(
      providers: [
        Provider<Clock>.value(value: clock),
        Provider.value(value: geometry),
        Provider.value(value: helix),
        Provider(
          create: (_) => ListStage(clock: clock, extent: geometry.extent),
          dispose: (_, ListStage stage) => stage.dispose(),
        ),
        Provider(
          create: (_) => CoverStage(clock: clock, geometry: geometry),
          dispose: (_, CoverStage stage) => stage.dispose(),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              HelixStage(clock: clock, geometry: helix, count: count),
        ),
        ChangeNotifierProvider(create: (_) => CardShapeChoice()),
        ChangeNotifierProvider(
          create: (context) => ListsController(
            motion: MotionGroup([
              context.read<ListStage>(),
              context.read<HelixStage>(),
            ]),
            initial: ListsState.initial(count: count),
          ),
        ),
      ],
      child: MaterialApp(
        title: 'gerak lists',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorSchemeSeed: Palette.seed,
          scaffoldBackgroundColor: Palette.night,
        ),
        home: const ListsPage(),
      ),
    );
  }
}
