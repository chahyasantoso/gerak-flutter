import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/scene_effect.dart';
import '../domain/scene_script.dart';
import 'scene_cycle.dart';
import 'scene_motion.dart';
import 'scene_parts.dart';

/// The scene on a looping timeline: [buildCycle] makes the scene on the timeline's own clock, so
/// any time shows the same poses however it was reached, and the scrubber can hold or drag it.
final class SceneStage implements SceneMotion {
  final SceneParts parts = SceneParts();
  late final Timeline timeline;

  SceneStage({required Clock clock}) {
    final names = {for (final node in parts.all) node: node.name};
    timeline = createTimeline<Object>(
      clock: clock,
      writer: WidgetWriter(),
      ms: Script.cycleMs,
      loop: true,
      label: (node) => names[node] ?? '$node',
      build: (engine) => buildCycle(engine, parts),
    );
    // Shows scene time 0 at once, so the first frame draws every part at rest.
    timeline.seek(0);
  }

  /// Calls [listener] with the scene time and whether it plays, after each show, play and pause.
  /// Returns a function that stops it.
  void Function() listen(void Function(double ms, bool playing) listener) =>
      timeline.onTime((time) => listener(time, timeline.playing));

  @override
  void play(SceneEffect effect) {
    switch (effect) {
      case Play():
        timeline.play();
      case Pause():
        timeline.pause();
      case Seek(:final ms, play: final andPlay):
        timeline
          ..pause()
          ..seek(ms);
        if (andPlay) timeline.play();
      case Unchanged():
        return;
    }
  }

  void dispose() => timeline.dispose();
}
