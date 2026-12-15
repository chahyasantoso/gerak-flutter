import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/reel_effect.dart';
import '../domain/reel_script.dart';
import 'reel_motion.dart';
import 'reel_parts.dart';
import 'reel_piece.dart';

/// The piece on a timeline that plays once: [buildPiece] makes the scene on the timeline's own
/// clock, so any time shows the same poses however it was reached. That is what lets the scrubber
/// hold or drag it, and the reel render draw the same frames every time.
final class ReelStage implements ReelMotion {
  final ReelParts parts = ReelParts();
  late final Timeline timeline;

  ReelStage({required Clock clock}) {
    final names = {for (final node in parts.all) node: node.name};
    timeline = createTimeline<Object>(
      clock: clock,
      writer: WidgetWriter(),
      ms: Script.lengthMs,
      label: (node) => names[node] ?? '$node',
      build: (engine) => buildPiece(engine, parts),
    );
    // Shows scene time 0 at once, so the first frame draws every part at rest.
    timeline.seek(0);
  }

  /// Calls [listener] with the scene time and whether it plays, after each show, play and pause.
  /// Returns a function that stops it.
  void Function() listen(void Function(double ms, bool playing) listener) =>
      timeline.onTime((time) => listener(time, timeline.playing));

  @override
  void play(ReelEffect effect) {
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
