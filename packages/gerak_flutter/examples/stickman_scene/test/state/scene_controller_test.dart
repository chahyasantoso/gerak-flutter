import 'package:stickman_scene/src/domain/scene_effect.dart';
import 'package:stickman_scene/src/domain/scene_script.dart';
import 'package:stickman_scene/src/domain/scene_state.dart';
import 'package:stickman_scene/src/motion/scene_motion.dart';
import 'package:stickman_scene/src/state/scene_controller.dart';
import 'package:flutter_test/flutter_test.dart';

final class RecordingMotion implements SceneMotion {
  final List<SceneEffect> played = [];

  @override
  void play(SceneEffect effect) => played.add(effect);
}

void main() {
  late RecordingMotion motion;
  late SceneController controller;
  late int notified;

  setUp(() {
    motion = RecordingMotion();
    controller = SceneController(motion: motion);
    notified = 0;
    controller.addListener(() => notified++);
  });

  test('start, toggle and restart reach the motion and tell listeners', () {
    controller
      ..start()
      ..togglePlay()
      ..restart();
    expect(motion.played, [
      isA<Play>(),
      isA<Pause>(),
      const Seek(0, play: true),
    ]);
    expect(notified, 3);
    expect(controller.state.playing, isTrue);
  });

  test('times shown tell listeners only when the beat or loop changes', () {
    controller.start();
    notified = 0;
    for (var ms = 0.0; ms < Script.crouchMs; ms += 16) {
      controller.timeShown(ms, true);
    }
    expect(notified, 0);
    controller.timeShown(Script.crouchMs, true);
    expect(notified, 1);
    controller
      ..timeShown(Script.curtainMs, true)
      ..timeShown(10, true);
    expect(controller.state.loops, 1);
    expect(motion.played, [isA<Play>()]);
  });

  test('reduced motion starts on the still frame', () {
    final calm = SceneController(
      motion: motion,
      initial: const SceneState(reduced: true),
    )..start();
    expect(motion.played, [const Seek(Script.stillMs, play: false)]);
    expect(calm.state.playing, isFalse);
  });

  test('does nothing once disposed', () {
    controller.dispose();
    controller.start();
    expect(motion.played, isEmpty);
  });
}
