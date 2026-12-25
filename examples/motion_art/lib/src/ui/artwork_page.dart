import 'package:flutter/widgets.dart';
import 'package:gerak/tools.dart' show motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/workout.dart';
import '../motion/actor.dart';
import '../motion/artwork.dart';
import '../motion/cast.dart' show actorProp, washReachesEdges;
import '../motion/scene.dart' show groundDelay;
import '../state/workout_controller.dart';
import 'actor_painter.dart';
import 'artwork_view.dart';
import 'controls.dart';
import 'grain.dart';
import 'palette.dart';

/// The demo: the artwork over the whole screen, the exercise's name and the buttons.
class ArtworkPage extends StatefulWidget {
  final Grain grain;

  const ArtworkPage({super.key, required this.grain});

  @override
  State<ArtworkPage> createState() => _ArtworkPageState();
}

class _ArtworkPageState extends State<ArtworkPage> {
  late final ActorPainter _painter = ActorPainter(widget.grain);
  late final CanvasWriter<Actor> _canvas = CanvasWriter(
    draw: _painter.draw,
    selfFade: true,
  );
  late final GerakStage _stage = GerakStage(
    writer: routeWriters(WidgetWriter(), _canvas),
  );
  late final WorkoutController _workout = WorkoutController(
    artwork: artworkWith(
      motionScene(_stage.engine, (_, props) => props![actorProp]! as Actor),
    ),
    after: _stage.engine.after,
  );

  /// What the title and the buttons show. It follows the workout once the new scene's ground is
  /// behind them, since their colours are made for that ground.
  late Phase _shown = _workout.phase;
  void Function()? _stopWaiting;

  @override
  void initState() {
    super.initState();
    _workout.addListener(_follow);
  }

  void _follow() {
    _stopWaiting?.call();
    final phase = _workout.phase;
    if (_groundOf(phase) == _groundOf(_shown)) {
      setState(() => _shown = phase);
      return;
    }
    _stopWaiting = _stage.engine.after(
      groundDelay + washReachesEdges,
      () => setState(() => _shown = phase),
    );
  }

  @override
  void dispose() {
    _stopWaiting?.call();
    _workout.dispose();
    _stage.dispose();
    _painter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = lookOf(_groundOf(_shown));
    return GerakStageScope(
      stage: _stage,
      child: GerakMotionScope(
        engine: _stage.engine,
        child: ColoredBox(
          color: lookOf(Ground.squat).base,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ArtworkView(canvas: _canvas, grain: widget.grain),
              SafeArea(
                minimum: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SceneTitle(phase: _shown, look: look),
                    const Spacer(),
                    Controls(
                      phase: _shown,
                      pace: _workout.pace,
                      look: look,
                      onPress: _workout.press,
                      onTogglePace: _workout.togglePace,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Ground _groundOf(Phase phase) => switch (phase) {
  Working(exercise: Exercise.squat) => Ground.squat,
  Working(exercise: Exercise.row) => Ground.row,
  Resting() => Ground.rest,
};
