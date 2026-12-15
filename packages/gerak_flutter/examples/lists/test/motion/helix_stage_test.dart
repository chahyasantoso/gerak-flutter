import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:lists/src/domain/helix_geometry.dart';
import 'package:lists/src/domain/lists_effect.dart';
import 'package:lists/src/motion/helix_stage.dart';

const geometry = HelixGeometry(reach: 3);

void main() {
  late ManualClock clock;
  late HelixStage stage;

  setUp(() {
    clock = ManualClock();
    stage = HelixStage(clock: clock, geometry: geometry, count: 10);
  });
  tearDown(() => stage.dispose());

  List<int> indices() => [for (final card in stage.cards) card.index];

  test('builds only the cards within reach of the front', () {
    expect(indices(), [0, 1, 2]);
  });

  test('the scroll turns the helix, with no spring of its own', () {
    stage.scrollTo(4.5);
    clock.step(16);
    expect(indices(), [2, 3, 4, 5, 6, 7]);
    final card = stage.cards.firstWhere((card) => card.index == 5);
    expect(card.node.pose, geometry.poseAt(0.5));
  });

  test('tells the scene only when the cards built change', () {
    var notified = 0;
    stage.addListener(() => notified++);
    stage.scrollTo(0.5);
    expect(notified, 1);
    stage.scrollTo(0.6);
    expect(notified, 1);
  });

  test('grows and shrinks with the list', () {
    stage.scrollTo(9);
    expect(indices(), [7, 8, 9]);
    stage.play(const ItemAdded(11, 0), (_) {});
    expect(stage.count, 11);
    expect(indices(), [7, 8, 9, 10]);
    stage.play(const ItemRemoved(11, 0), (_) {});
    stage.play(const ItemRemoved(1, 0), (_) {});
    expect(indices(), [7, 8]);
  });
}
