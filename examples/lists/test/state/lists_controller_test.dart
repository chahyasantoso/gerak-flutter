import 'package:flutter_test/flutter_test.dart';
import 'package:lists/src/domain/lists_effect.dart';
import 'package:lists/src/domain/lists_event.dart';
import 'package:lists/src/domain/lists_state.dart';
import 'package:lists/src/motion/lists_motion.dart';
import 'package:lists/src/state/lists_controller.dart';

/// Keeps every effect, and the way to send events back.
final class RecordingMotion implements ListsMotion {
  final effects = <ListsEffect>[];
  SendEvent? send;

  @override
  void play(ListsEffect effect, SendEvent send) {
    effects.add(effect);
    this.send = send;
  }
}

void main() {
  late RecordingMotion motion;
  late ListsController controller;
  late int notified;

  setUp(() {
    motion = RecordingMotion();
    controller = ListsController(
      motion: motion,
      initial: ListsState.initial(count: 3),
    );
    notified = 0;
    controller.addListener(() => notified++);
  });

  test('hands each effect to the motion and tells its listeners', () {
    controller.add();
    expect(motion.effects.single, isA<ItemAdded>());
    expect(controller.items.first.id, 4);
    expect(notified, 1);
  });

  test(
    'a delete marks the item as leaving until the motion says its exit ended',
    () {
      controller.remove(2);
      expect(controller.isLeaving(2), isTrue);
      expect(controller.items.length, 3);

      motion.send!(const ItemGone(2));
      expect(controller.isLeaving(2), isFalse);
      expect([for (final item in controller.items) item.id], [1, 3]);
      expect(motion.effects.last, isA<ItemRemoved>());
      expect(notified, 2);
    },
  );

  test('an event that changes nothing reaches neither the motion nor the listeners', () {
    controller.show(Section.animated);
    expect(motion.effects, isEmpty);
    expect(notified, 0);
  });

  test('switches section', () {
    controller.show(Section.coverFlow);
    expect(controller.section, Section.coverFlow);
    expect(motion.effects.single, isA<SectionShown>());
  });

  test('ignores an exit that ends after it is disposed', () {
    controller.remove(1);
    final send = motion.send!;
    controller.dispose();
    send(const ItemGone(1));
    expect(controller.isLeaving(1), isTrue);
  });

  test('shuffle reorders the items and hands the new order to the motion', () {
    controller.shuffle();
    final effect = motion.effects.single as ItemsReordered;
    expect(effect.ids, [for (final item in controller.items) item.id]);
    expect(effect.ids.toSet(), {1, 2, 3});
    expect(notified, 1);
  });
}
