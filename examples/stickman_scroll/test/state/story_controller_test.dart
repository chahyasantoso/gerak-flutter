import 'package:flutter_test/flutter_test.dart';
import 'package:stickman_scroll/src/domain/story_effect.dart';
import 'package:stickman_scroll/src/motion/story_motion.dart';
import 'package:stickman_scroll/src/state/story_controller.dart';

final class RecordingMotion implements StoryMotion {
  final effects = <StoryEffect>[];

  @override
  void play(StoryEffect effect) => effects.add(effect);
}

void main() {
  late RecordingMotion motion;
  late StoryController controller;
  late int notified;

  setUp(() {
    motion = RecordingMotion();
    controller = StoryController(motion: motion);
    notified = 0;
    controller.addListener(() => notified++);
  });

  test('hands each effect to the motion and tells listeners when the state changes', () {
    controller.chapterSeen(0);
    expect(motion.effects.single, isA<ChapterRevealed>());
    expect(controller.state.revealed, {0});
    expect(notified, 1);
  });

  test('a gust plays every tap without telling listeners', () {
    controller
      ..tapRig()
      ..tapRig();
    expect(motion.effects, [isA<Gust>(), isA<Gust>()]);
    expect(notified, 0);
  });

  test('an event that changes nothing plays nothing', () {
    controller
      ..chapterSeen(1)
      ..chapterSeen(1)
      ..hoverRig(false);
    expect(motion.effects.length, 1);
    expect(notified, 1);
  });

  test('does nothing once disposed', () {
    controller.dispose();
    controller.chapterSeen(3);
    expect(motion.effects, isEmpty);
  });
}
