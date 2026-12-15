import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:landscape/src/domain/landscape_effect.dart';
import 'package:landscape/src/domain/stage_size.dart';
import 'package:landscape/src/motion/landscape_stage.dart';

void main() {
  late ManualClock clock;
  late LandscapeStage stage;

  setUp(() {
    clock = ManualClock();
    stage = LandscapeStage(clock: clock);
  });
  tearDown(() => stage.dispose());

  /// Every node's pose now, by name.
  Map<String, Pose> poses() => {
    for (final part in [
      ...stage.stars,
      stage.sun,
      ...stage.clouds,
      ...stage.ripples,
      ...stage.bamboo,
      stage.bike,
      stage.backWheel,
      stage.crank,
      stage.pelican,
      ...stage.birds,
      ...stage.petals,
      ...stage.lanterns,
    ])
      part.node.name: Map.of(part.node.pose),
  };

  void expectSame(Map<String, Pose> a, Map<String, Pose> b) {
    for (final MapEntry(key: name, value: pose) in a.entries) {
      for (final MapEntry(:key, :value) in pose.entries) {
        final other = b[name]![key]!;
        // Turns count whole circles, so compare them round the circle.
        final diff = key == 'rotate' ? (value - other) % 360 : value - other;
        expect(
          diff.abs() < 1e-6 || (360 - diff.abs()) < 1e-6,
          isTrue,
          reason: '$name $key: $value vs $other',
        );
      }
    }
  }

  test('the loop ends where it began', () {
    clock.step(16);
    final start = poses();
    clock.to(16 + loopMs);
    expectSame(start, poses());
  });

  test('parts keep moving through the loop', () {
    clock.step(16);
    final start = poses();
    clock.step(3000);
    final later = poses();
    expect(later['bike']!['x'], greaterThan(start['bike']!['x']! + 300));
    expect(
      later['back wheel']!['rotate'],
      isNot(start['back wheel']!['rotate']),
    );
  });

  test('a ring grows, fades and takes itself out', () {
    clock.step(16);
    stage.play(const Ring(300, 80, 1));
    expect(stage.rings.all, hasLength(1));
    final node = stage.rings.all.single.part.node;
    clock.step(16);
    final early = node.pose['scale']!;
    clock.step(500);
    expect(node.pose['scale'], greaterThan(early));
    expect(node.pose['opacity'], lessThan(0.85));
    for (var t = 0; t < 40; t++) {
      clock.step(16);
    }
    expect(stage.rings.all, isEmpty);
  });

  test('a gust lifts the bike, then it settles back on the road', () {
    clock.step(16);
    stage.play(const Gust());
    var highest = 0.0;
    var steepest = 0.0;
    for (var t = 0; t < 30; t++) {
      clock.step(16);
      final pose = stage.bike.node.pose;
      if (pose['y']! < highest) highest = pose['y']!;
      if (pose['rotate']! < steepest) steepest = pose['rotate']!;
    }
    // The loop alone bounces ±1.4 px and rocks ±0.8°.
    expect(highest, lessThan(-4));
    expect(steepest, lessThan(-2));
    for (var t = 0; t < 300; t++) {
      clock.step(16);
    }
    expect(stage.bike.node.pose['y']!.abs(), lessThan(1.5));
  });

  test('rapid gusts never ratchet the bike away', () {
    clock.step(16);
    for (var i = 0; i < 8; i++) {
      stage.play(const Gust());
      clock.step(60);
    }
    for (var t = 0; t < 300; t++) {
      clock.step(16);
    }
    expect(stage.bike.node.pose['y']!.abs(), lessThan(1.5));
  });

  test('the pointer shifts near layers more than far ones', () {
    clock.step(16);
    stage.play(const Parallax(1, 0));
    for (var t = 0; t < 120; t++) {
      clock.step(16);
    }
    final far = stage.ridges.first.node.pose['x']!;
    final near = stage.ridges.last.node.pose['x']!;
    expect(far, closeTo(-28 * 0.14, 0.05));
    expect(near, closeTo(-28 * 0.72, 0.05));
  });

  test('reduced motion draws one still scene and ignores effects', () {
    final calmClock = ManualClock();
    final calm = LandscapeStage(clock: calmClock, reduced: true);
    final before = calm.bike.node.pose['x'];
    calm.play(const Gust());
    calm.play(const Ring(10, 40, 1));
    calmClock.step(3000);
    expect(calm.bike.node.pose['x'], before);
    expect(calm.rings.all, isEmpty);
    calm.dispose();
  });
}
