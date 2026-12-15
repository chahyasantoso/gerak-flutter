import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import 'src/domain/reel_state.dart';
import 'src/motion/reel_stage.dart';
import 'src/state/reel_controller.dart';
import 'src/ui/reel_page.dart';
import 'src/ui/palette.dart';

/// Wires the reel: the stage with its timeline, the controller over it, and the page. The
/// controller hears every time the timeline shows, so the scrubber's play, pause and drags keep
/// its state true.
class ReelApp extends StatelessWidget {
  /// The page clock the timeline plays on; a [FrameClock] when null.
  final Clock? clock;

  /// Forces reduced motion on or off; the platform's setting when null.
  final bool? reduced;

  const ReelApp({super.key, this.clock, this.reduced});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'gerak reel',
    color: Palette.night,
    debugShowCheckedModeBanner: false,
    textStyle: const TextStyle(color: Palette.ink, fontFamily: 'Roboto'),
    builder: (context, _) {
      final calm = reduced ?? reducedMotion(context);
      return MultiProvider(
        providers: [
          Provider(
            create: (_) => ReelStage(clock: clock ?? FrameClock()),
            dispose: (_, ReelStage stage) => stage.dispose(),
          ),
          ChangeNotifierProvider(
            create: (context) {
              final stage = context.read<ReelStage>();
              final controller = ReelController(
                motion: stage,
                initial: ReelState(reduced: calm),
              );
              stage.listen(controller.timeShown);
              return controller..start();
            },
          ),
        ],
        child: const ReelPage(),
      );
    },
  );
}
