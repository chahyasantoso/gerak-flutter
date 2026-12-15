import 'package:flutter_test/flutter_test.dart';
import 'package:reel/src/domain/reel_effect.dart';
import 'package:reel/src/domain/reel_state.dart';
import 'package:reel/src/motion/reel_motion.dart';
import 'package:reel/src/state/reel_controller.dart';

final class _Recorder implements ReelMotion {
  final effects = <ReelEffect>[];

  @override
  void play(ReelEffect effect) => effects.add(effect);
}

void main() {
  test('hands effects to the motion and notifies only on a change', () {
    final motion = _Recorder();
    final controller = ReelController(motion: motion);
    var notified = 0;
    controller.addListener(() => notified++);

    controller.start();
    expect(motion.effects, [isA<Play>()]);
    expect(notified, 1);

    controller.timeShown(400, true);
    expect(notified, 1, reason: 'still playing, nothing changed');

    controller.togglePlay();
    expect(motion.effects.last, isA<Pause>());
    expect(notified, 2);

    controller.replay();
    expect(motion.effects.last, const Seek(0, play: true));
    expect(controller.state, const ReelState(playing: true));
    controller.dispose();
  });

  test('does nothing once disposed', () {
    final motion = _Recorder();
    final controller = ReelController(motion: motion)..dispose();
    controller.start();
    expect(motion.effects, isEmpty);
  });
}
