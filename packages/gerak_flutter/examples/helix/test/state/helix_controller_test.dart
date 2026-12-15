import 'package:flutter_test/flutter_test.dart';
import 'package:helix/src/domain/helix_effect.dart';
import 'package:helix/src/motion/helix_motion.dart';
import 'package:helix/src/state/helix_controller.dart';

final class RecordingMotion implements HelixMotion {
  final played = <HelixEffect>[];

  @override
  void play(HelixEffect effect) => played.add(effect);
}

void main() {
  late RecordingMotion motion;
  late HelixController helix;
  late int notified;

  setUp(() {
    motion = RecordingMotion();
    helix = HelixController(motion: motion, count: 10);
    notified = 0;
    helix.addListener(() => notified += 1);
  });

  test('starts browsing at the first card', () {
    expect(helix.focused, 0);
    expect(helix.isTouring, isFalse);
    expect(helix.canStepBack, isFalse);
    expect(helix.canStepOn, isTrue);
  });

  test(
    'a drag plays every move but notifies only when the front card changes',
    () {
      helix
        ..dragBy(0.2)
        ..dragBy(0.2);
      expect(motion.played, hasLength(2));
      expect(motion.played.every((e) => e is SpinTo && e.follow), isTrue);
      expect(notified, 0);
      helix.dragBy(0.2); // 0.6 rounds to card 1
      expect(helix.focused, 1);
      expect(notified, 1);
    },
  );

  test('a fling lands on a card', () {
    helix
      ..dragBy(0.3)
      ..release(10);
    expect((motion.played.last as SpinTo).target, 3);
    expect(helix.focused, 3);
  });

  test('a tap picks the card', () {
    helix.focus(6);
    expect((motion.played.single as Picked).index, 6);
    expect(helix.focused, 6);
  });

  test(
    'a tour starts at the front card, locks the controls and resumes there',
    () {
      helix
        ..stepBy(1)
        ..stepBy(1)
        ..toggleTour();
      expect(helix.isTouring, isTrue);
      expect((motion.played.last as TourStarted).from, 2);
      expect(helix.canStepBack, isFalse);
      expect(helix.canStepOn, isFalse);

      final before = motion.played.length;
      helix
        ..dragBy(3)
        ..focus(8);
      expect(motion.played, hasLength(before));

      helix.toggleTour();
      expect(helix.isTouring, isFalse);
      expect((motion.played.last as TourEnded).resume, 2);
      expect(helix.focused, 2);
    },
  );
}
