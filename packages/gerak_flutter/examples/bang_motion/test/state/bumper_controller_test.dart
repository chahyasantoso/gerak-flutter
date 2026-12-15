import 'package:bang_motion/src/domain/bumper_effect.dart';
import 'package:bang_motion/src/domain/bumper_script.dart';
import 'package:bang_motion/src/domain/bumper_state.dart';
import 'package:bang_motion/src/motion/bumper_motion.dart';
import 'package:bang_motion/src/state/bumper_controller.dart';
import 'package:flutter_test/flutter_test.dart';

final class RecordingMotion implements BumperMotion {
  final List<BumperEffect> played = [];

  @override
  void play(BumperEffect effect) => played.add(effect);
}

void main() {
  late RecordingMotion motion;
  late BumperController controller;
  late int notified;

  setUp(() {
    motion = RecordingMotion();
    controller = BumperController(motion: motion);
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
    for (var ms = 0.0; ms < Script.accentsMs; ms += 16) {
      controller.timeShown(ms, true);
    }
    expect(notified, 0);
    controller.timeShown(Script.accentsMs, true);
    expect(notified, 1);
    controller
      ..timeShown(Script.exitMs, true)
      ..timeShown(10, true);
    expect(controller.state.loops, 1);
    expect(motion.played, [isA<Play>()]);
  });

  test('reduced motion starts on the still frame', () {
    final calm = BumperController(
      motion: motion,
      initial: const BumperState(reduced: true),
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
