import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:helix/src/domain/helix_effect.dart';
import 'package:helix/src/domain/helix_geometry.dart';
import 'package:helix/src/motion/helix_stage.dart';

const geometry = HelixGeometry(reach: 3);

void main() {
  late ManualClock clock;
  late HelixStage stage;

  setUp(() {
    clock = ManualClock();
    stage = HelixStage(clock: clock, geometry: geometry, count: 20);
  });
  tearDown(() => stage.dispose());

  /// Steps the clock in 16 ms frames for [ms], letting the window catch up after each.
  Future<void> run(double ms) async {
    for (var t = 0.0; t < ms; t += 16) {
      clock.step(16);
      await Future<void>.delayed(Duration.zero);
    }
  }

  List<int> indices() => [for (final card in stage.cards) card.index];

  test('builds only the cards within reach of the front', () {
    expect(indices(), [0, 1, 2]);
    final front = stage.cards.first.node.pose;
    expect(front['x'], 0);
    expect(front['depth'], 0);
  });

  test('a spin glides there, building cards on the way and dropping the ones left behind', () async {
    stage.play(const SpinTo(10));
    // Every card between here and there exists at once, so a fast turn shows no gap.
    expect(indices(), containsAll([0, 5, 10, 12]));
    await run(3000);
    expect(stage.spin, 10);
    expect(indices(), [8, 9, 10, 11, 12]);
    final front = stage.cards.firstWhere((c) => c.index == 10).node.pose;
    expect(front['x'], closeTo(0, 1e-9));
    expect(front['depth'], closeTo(0, 1e-9));
  });

  test('tells its listeners when the set of cards changes', () async {
    var notified = 0;
    stage.addListener(() => notified += 1);
    stage.play(const SpinTo(1));
    await run(3000);
    expect(notified, greaterThan(0));
    final settled = notified;
    await run(500);
    expect(notified, settled);
  });

  test('a picked card wobbles and settles upright at the front', () async {
    stage.play(const Picked(2));
    await run(120);
    final card = stage.cards.firstWhere((c) => c.index == 2);
    expect(card.node.pose['rotate'], isNot(0));
    await run(3000);
    expect(card.node.pose['rotate'], closeTo(0, 1e-6));
    expect(card.node.pose['depth'], closeTo(0, 1e-9));
  });

  test('ignores the tour, and resumes where the tour says', () async {
    stage.play(const TourStarted(0));
    expect(indices(), [0, 1, 2]);
    stage.play(const TourEnded(4));
    await run(3000);
    expect(stage.spin, 4);
  });
}
