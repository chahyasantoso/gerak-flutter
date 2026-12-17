import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import 'src/domain/bumper_state.dart';
import 'src/motion/bumper_stage.dart';
import 'src/state/bumper_controller.dart';
import 'src/ui/bumper_page.dart';
import 'src/ui/palette.dart';

/// Wires the bumper: the stage with its timeline, the controller over it, and the page. The
/// controller hears every time the timeline shows, so the scrubber's play, pause and drags keep
/// its state true.
class BumperApp extends StatelessWidget {
  /// The page clock the timeline plays on; a [FrameClock] when null.
  final Clock? clock;

  /// Forces reduced motion on or off; the platform's setting when null.
  final bool? reduced;

  const BumperApp({super.key, this.clock, this.reduced});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'gerak bang-motion',
    color: Palette.night,
    debugShowCheckedModeBanner: false,
    textStyle: const TextStyle(color: Palette.ink, fontFamily: 'Roboto'),
    builder: (context, _) {
      final calm = reduced ?? reducedMotion(context);
      return MultiProvider(
        providers: [
          Provider(
            create: (_) => BumperStage(clock: clock ?? FrameClock()),
            dispose: (_, BumperStage stage) => stage.dispose(),
          ),
          ChangeNotifierProvider(
            create: (context) {
              final stage = context.read<BumperStage>();
              final controller = BumperController(
                motion: stage,
                initial: BumperState(reduced: calm),
              );
              stage.listen(controller.timeShown);
              return controller..start();
            },
          ),
        ],
        child: const BumperPage(),
      );
    },
  );
}
