import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import 'src/domain/landscape_state.dart';
import 'src/motion/landscape_stage.dart';
import 'src/state/landscape_controller.dart';
import 'src/ui/landscape_page.dart';
import 'src/ui/palette.dart';

/// Wires the landscape: one gerak stage, the controller over it, and the page.
class LandscapeApp extends StatelessWidget {
  /// The engine's clock; a [FrameClock] when null.
  final Clock? clock;

  /// Forces reduced motion on or off; the platform's setting when null.
  final bool? reduced;

  const LandscapeApp({super.key, this.clock, this.reduced});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'gerak landscape',
    color: Palette.night,
    debugShowCheckedModeBanner: false,
    textStyle: const TextStyle(color: Palette.hint, fontFamily: 'Roboto'),
    builder: (context, _) {
      final calm = reduced ?? reducedMotion(context);
      return MultiProvider(
        providers: [
          Provider(
            create: (_) =>
                LandscapeStage(clock: clock ?? FrameClock(), reduced: calm),
            dispose: (_, LandscapeStage stage) => stage.dispose(),
          ),
          ChangeNotifierProvider(
            create: (context) => LandscapeController(
              motion: context.read<LandscapeStage>(),
              initial: LandscapeState(reduced: calm),
            ),
          ),
        ],
        child: const LandscapePage(),
      );
    },
  );
}
