import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import 'src/motion/story_stage.dart';
import 'src/state/story_controller.dart';
import 'src/ui/palette.dart';
import 'src/ui/story_page.dart';

/// Wires the story: one gerak stage, the controller over it, and the page.
class StoryApp extends StatelessWidget {
  /// The engine's clock; a [FrameClock] when null.
  final Clock? clock;

  /// Forces reduced motion on or off; the platform's setting when null.
  final bool? reduced;

  const StoryApp({super.key, this.clock, this.reduced});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'gerak stickman scroll',
    color: Palette.night,
    debugShowCheckedModeBanner: false,
    textStyle: const TextStyle(color: Palette.ink, fontFamily: 'Roboto'),
    builder: (context, _) {
      final calm = reduced ?? reducedMotion(context);
      return MultiProvider(
        providers: [
          Provider(
            create: (_) =>
                StoryStage(clock: clock ?? FrameClock(), reduced: calm),
            dispose: (_, StoryStage stage) => stage.dispose(),
          ),
          ChangeNotifierProvider(
            create: (context) =>
                StoryController(motion: context.read<StoryStage>()),
          ),
        ],
        child: const StoryPage(),
      );
    },
  );
}
