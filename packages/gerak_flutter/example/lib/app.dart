import 'package:flutter/widgets.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import 'src/domain/flavour.dart';
import 'src/motion/jar_stage.dart';
import 'src/motion/motion_group.dart';
import 'src/motion/title_stage.dart';
import 'src/state/jar_controller.dart';
import 'src/ui/crumb_painter.dart';
import 'src/ui/jar_page.dart';
import 'src/ui/palette.dart';

/// Wires the demo: one clock and one random stream, the two gerak stages, the controller over
/// them, and the page.
class JarApp extends StatelessWidget {
  /// The engine's clock; a [FrameClock] on a stopwatch when null.
  final Clock? clock;

  /// Seeds the random stream, so a run with the same taps looks the same.
  final double seed;

  const JarApp({super.key, this.clock, this.seed = 2026});

  @override
  Widget build(BuildContext context) {
    final random = seeded(seed);
    final clock = this.clock ?? FrameClock();
    return MultiProvider(
      providers: [
        Provider(
          create: (_) => TitleStage(clock: clock),
          dispose: (_, title) => title.dispose(),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              JarStage(clock: clock, random: random, drawCrumb: drawCrumb),
        ),
        ChangeNotifierProvider(
          create: (context) => JarController(
            motion: MotionGroup([
              context.read<JarStage>(),
              context.read<TitleStage>(),
            ]),
            pickFlavour: () =>
                Flavour.values[(random() * Flavour.values.length).floor()],
          ),
        ),
      ],
      child: const Directionality(
        textDirection: TextDirection.ltr,
        child: DefaultTextStyle(
          style: TextStyle(fontSize: 16, color: Palette.ink),
          child: ColoredBox(color: Palette.paper, child: JarPage()),
        ),
      ),
    );
  }
}
