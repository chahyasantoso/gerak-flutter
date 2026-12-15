import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import 'src/domain/scene_state.dart';
import 'src/motion/scene_stage.dart';
import 'src/state/scene_controller.dart';
import 'src/ui/scene_page.dart';
import 'src/ui/palette.dart';

/// Wires the scene: the stage with its timeline, the controller over it, and the page. The
/// controller hears every time the timeline shows, so the scrubber's play, pause and drags keep
/// its state true.
class SceneApp extends StatelessWidget {
  /// The page clock the timeline plays on; a [FrameClock] when null.
  final Clock? clock;

  /// Forces reduced motion on or off; the platform's setting when null.
  final bool? reduced;

  const SceneApp({super.key, this.clock, this.reduced});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'gerak stickman scene',
    color: Palette.page,
    debugShowCheckedModeBanner: false,
    textStyle: const TextStyle(color: Palette.ink, fontFamily: 'Roboto'),
    builder: (context, _) {
      final calm = reduced ?? reducedMotion(context);
      return MultiProvider(
        providers: [
          Provider(
            create: (_) => SceneStage(clock: clock ?? FrameClock()),
            dispose: (_, SceneStage stage) => stage.dispose(),
          ),
          ChangeNotifierProvider(
            create: (context) {
              final stage = context.read<SceneStage>();
              final controller = SceneController(
                motion: stage,
                initial: SceneState(reduced: calm),
              );
              stage.listen(controller.timeShown);
              return controller..start();
            },
          ),
        ],
        child: const ScenePage(),
      );
    },
  );
}
