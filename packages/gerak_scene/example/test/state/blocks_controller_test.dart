import 'package:blocks/src/domain/blocks_effect.dart';
import 'package:blocks/src/domain/layout.dart';
import 'package:blocks/src/motion/blocks_motion.dart';
import 'package:blocks/src/state/blocks_controller.dart';
import 'package:flutter_test/flutter_test.dart';

final class FakeMotion implements BlocksMotion {
  final List<BlocksEffect> played = [];
  Object? failWith;
  int loads = 0;

  @override
  Future<void> load() async {
    loads++;
    if (failWith != null) throw failWith!;
  }

  @override
  void play(BlocksEffect effect) => played.add(effect);
}

void main() {
  test('starts by loading, then enters the ring', () async {
    final motion = FakeMotion();
    final controller = BlocksController(motion: motion);
    expect(controller.isLoading, isTrue);
    await controller.start();
    expect(motion.loads, 1);
    expect(controller.layout, Layout.ring);
    expect(motion.played.single, isA<Enter>());
  });

  test('a failed load is kept for the page and plays nothing', () async {
    final motion = FakeMotion()..failWith = Exception('no GPU');
    final controller = BlocksController(motion: motion);
    var told = 0;
    controller.addListener(() => told++);
    await controller.start();
    expect(controller.loadError, isA<Exception>());
    expect(controller.isLoading, isTrue);
    expect(motion.played, isEmpty);
    expect(told, 1);
    controller.arrange(Layout.tower);
    expect(motion.played, isEmpty);
  });

  test(
    'hands each effect to the motion and tells listeners only on change',
    () async {
      final motion = FakeMotion();
      final controller = BlocksController(motion: motion);
      await controller.start();
      var told = 0;
      controller.addListener(() => told++);
      controller.arrange(Layout.tower);
      controller.arrange(Layout.tower);
      controller.pickNext();
      controller.drop();
      controller.drop();
      expect(told, 3);
      expect(motion.played.map((e) => e.runtimeType), [
        Enter,
        Rearrange,
        Pick,
        Pick,
      ]);
      expect(controller.picked, isNull);
    },
  );
}
