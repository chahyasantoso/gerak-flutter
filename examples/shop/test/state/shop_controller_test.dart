import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/domain/shop_effect.dart';
import 'package:shop/src/domain/shop_state.dart';
import 'package:shop/src/motion/shop_motion.dart';
import 'package:shop/src/state/shop_controller.dart';

final class _Recording implements ShopMotion {
  final List<ShopEffect> played = [];

  @override
  void play(ShopEffect effect) => played.add(effect);
}

void main() {
  late _Recording motion;
  late ShopController controller;
  late int notified;

  setUp(() {
    motion = _Recording();
    controller = ShopController(motion: motion);
    notified = 0;
    controller.addListener(() => notified++);
  });

  tearDown(() => controller.dispose());

  test('start opens the shop and tells listeners', () {
    controller.start();
    expect(motion.played.single, isA<Opened>());
    expect(controller.state.started, isTrue);
    expect(notified, 1);
  });

  test('choosing a filter plays it; the same filter again plays and notifies nothing', () {
    controller
      ..start()
      ..choose(ToyCategory.vehicles)
      ..choose(ToyCategory.vehicles);
    expect(motion.played, hasLength(2));
    expect((motion.played.last as Filtered).shown.map((t) => t.id), [
      'digger',
      'train',
    ]);
    expect(notified, 2);
  });

  test('picking the same toy twice hops it twice but notifies once', () {
    controller
      ..start()
      ..pick('robot')
      ..pick('robot');
    expect(motion.played.whereType<Picked>(), hasLength(2));
    expect(controller.state.picked, 'robot');
    expect(notified, 2);
  });

  test('a reduced shop opens still', () {
    final reduced = ShopController(
      motion: motion,
      initial: const ShopState(reduced: true),
    )..start();
    expect((motion.played.single as Opened).reduced, isTrue);
    reduced.dispose();
  });

  test('after dispose, events do nothing', () {
    final other = ShopController(motion: motion)..dispose();
    other.start();
    expect(motion.played, isEmpty);
  });
}
