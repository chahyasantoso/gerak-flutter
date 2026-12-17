import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:lists/src/domain/lists_effect.dart';
import 'package:lists/src/domain/lists_event.dart';
import 'package:lists/src/domain/lists_state.dart';
import 'package:lists/src/motion/list_stage.dart';

/// A [ManualClock] that can say a frame is being drawn, as Flutter's clock does while it builds.
final class FrameManualClock implements FrameAwareClock {
  final ManualClock _clock = ManualClock();
  @override
  bool midFrame = false;

  @override
  double now() => _clock.now();

  @override
  void schedule(void Function() tick) => _clock.schedule(tick);

  void step(double ms) => _clock.step(ms);
}

void main() {
  late FrameManualClock clock;
  late ListStage stage;
  late List<ListsEvent> sent;

  setUp(() {
    clock = FrameManualClock();
    stage = ListStage(clock: clock, extent: 80);
    sent = [];
  });
  tearDown(() => stage.dispose());

  Future<void> run(double ms) async {
    for (var t = 0.0; t < ms; t += 16) {
      clock.step(16);
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('an item built for the first time springs in from the side', () async {
    final node = stage.attach(1);
    clock.step(16);
    expect(node.pose['opacity'], lessThan(0.5));
    expect(node.pose['x'], greaterThan(20));
    await run(1500);
    expect(node.pose['x'], closeTo(0, 0.5));
    expect(node.pose['opacity'], closeTo(1, 0.01));
  });

  test('items built together come in one after another', () async {
    final first = stage.attach(1);
    final third = (stage..attach(2)).attach(3);
    await run(80);
    expect(first.pose['x']!, lessThan(third.pose['x']!));
  });

  test('an item built again after scrolling back shows at rest', () async {
    stage.attach(1);
    await run(1500);
    stage.detach(1);
    final again = stage.attach(1);
    clock.step(16);
    expect(again.pose['x'], 0);
    expect(again.pose['opacity'], 1);
  });

  test('showing the list again plays the entrance again', () async {
    stage.attach(1);
    await run(1500);
    stage.detach(1);
    stage.play(const SectionShown(Section.animated), sent.add);
    final again = stage.attach(1);
    clock.step(16);
    expect(again.pose['opacity'], lessThan(0.5));
  });

  test('a deleted item is thrown out, then reported gone', () async {
    final node = stage.attach(1);
    await run(1500);
    stage.play(const ItemLeaving(1), sent.add);
    await run(200);
    expect(node.pose['x'], greaterThan(40));
    expect(sent, isEmpty);
    await run(600);
    expect(node.state, NodeState.removed);
    expect(sent.single, isA<ItemGone>());
    expect((sent.single as ItemGone).id, 1);
    expect(stage.has(1), isFalse);
  });

  test('an item scrolled away while thrown still finishes its exit and is reported gone', () async {
    stage.attach(1);
    await run(1500);
    stage.play(const ItemLeaving(1), sent.add);
    stage.detach(1);
    await run(800);
    expect(sent.single, isA<ItemGone>());
  });

  test(
    'a delete of an item not on screen is reported gone without a throw',
    () async {
      stage.play(const ItemLeaving(7), sent.add);
      await Future<void>.delayed(Duration.zero);
      expect((sent.single as ItemGone).id, 7);
    },
  );

  test('a scrolled-away item that was not deleted is not reported', () async {
    stage.attach(1);
    stage.detach(1);
    await Future<void>.delayed(Duration.zero);
    expect(sent, isEmpty);
  });

  test('when an item leaves, the ones below start where they were and rise into place', () async {
    final below = stage.attach(2);
    await run(1500);
    // Played while a frame builds, as the list moves the item in that frame: written at once.
    clock.midFrame = true;
    stage.play(const ItemRemoved(1, 0, below: [2]), sent.add);
    clock.midFrame = false;
    expect(below.pose['y'], 80);
    clock.step(16);
    expect(below.pose['y'], greaterThan(60));
    await run(1500);
    expect(below.pose['y'], closeTo(0, 0.5));
  });

  test(
    'when an item comes in above, the ones below start a place higher and drop',
    () async {
      final below = stage.attach(2);
      await run(1500);
      stage.play(const ItemAdded(3, 0, below: [2]), sent.add);
      clock.step(16);
      expect(below.pose['y'], lessThan(-60));
    },
  );

  test(
    'two widgets for one item share its node until the last lets go',
    () async {
      final node = stage.attach(1);
      expect(stage.attach(1), same(node));
      stage.detach(1);
      clock.step(16);
      expect(node.state, isNot(NodeState.removed));
      stage.detach(1);
      clock.step(16);
      expect(node.state, NodeState.removed);
    },
  );
}
