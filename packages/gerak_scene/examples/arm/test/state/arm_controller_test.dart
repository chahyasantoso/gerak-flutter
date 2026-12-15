import 'package:arm/src/domain/arm_effect.dart';
import 'package:arm/src/domain/spot.dart';
import 'package:arm/src/motion/arm_motion.dart';
import 'package:arm/src/state/arm_controller.dart';
import 'package:flutter_test/flutter_test.dart';

final class FakeMotion implements ArmMotion {
  final List<ArmEffect> played = [];
  Object? failWith;
  int loads = 0;

  @override
  Future<void> load() async {
    loads++;
    if (failWith != null) throw failWith!;
  }

  @override
  void play(ArmEffect effect) => played.add(effect);
}

void main() {
  test('starts by loading, then brings the arm in', () async {
    final motion = FakeMotion();
    final controller = ArmController(motion: motion);
    expect(controller.isLoading, isTrue);
    await controller.start();
    expect(motion.loads, 1);
    expect(controller.spot, Spot.front);
    expect(motion.played.single, isA<Appear>());
  });

  test('a failed load is kept for the page and plays nothing', () async {
    final motion = FakeMotion()..failWith = Exception('no GPU');
    final controller = ArmController(motion: motion);
    await controller.start();
    expect(controller.loadError, isA<Exception>());
    controller.reachFor(Spot.far);
    expect(motion.played, isEmpty);
  });

  test('hands each effect on and tells listeners only on change', () async {
    final motion = FakeMotion();
    final controller = ArmController(motion: motion);
    await controller.start();
    var told = 0;
    controller.addListener(() => told++);
    controller
      ..reachFor(Spot.overhead)
      ..reachFor(Spot.overhead)
      ..wander()
      ..wander()
      ..reachFor(Spot.behind);
    expect(told, 3);
    expect(motion.played.map((e) => e.runtimeType), [
      Appear,
      MoveTo,
      StartWander,
      MoveTo,
    ]);
    expect(controller.spot, Spot.behind);
    expect(controller.isWandering, isFalse);
  });

  test('a tapped point is played, and no spot is selected then', () async {
    final motion = FakeMotion();
    final controller = ArmController(motion: motion);
    await controller.start();
    controller.reachTo(2, 1);
    expect(controller.spot, isNull);
    final effect = motion.played.last as MoveToPoint;
    expect((effect.x, effect.y), (2.0, 1.0));
  });
}
