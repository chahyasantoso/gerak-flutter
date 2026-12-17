import 'package:flutter_test/flutter_test.dart';
import 'package:landscape/src/domain/landscape_effect.dart';
import 'package:landscape/src/domain/stage_size.dart';
import 'package:landscape/src/motion/landscape_motion.dart';
import 'package:landscape/src/state/landscape_controller.dart';

final class _Recorder implements LandscapeMotion {
  final played = <LandscapeEffect>[];

  @override
  void play(LandscapeEffect effect) => played.add(effect);
}

void main() {
  test('hands effects to the motion and notifies only on state changes', () {
    final motion = _Recorder();
    final controller = LandscapeController(motion: motion);
    var notified = 0;
    controller.addListener(() => notified++);

    controller.moved(640, 360);
    expect(motion.played, [const Parallax(0, 0)]);
    expect(notified, 0, reason: 'a move changes no state');

    controller.pressed(640, 100);
    expect(motion.played.last, const Gust());
    expect(controller.state.gusts, 1);
    expect(notified, 1);

    controller.pressed(640, lakeTop + 80);
    expect(motion.played.last, isA<Ring>());
    controller.released();
    expect(controller.state.drawing, isFalse);
    expect(notified, 3);
    controller.dispose();
  });
}
