import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:reel/src/domain/reel_effect.dart';
import 'package:reel/src/domain/reel_script.dart';
import 'package:reel/src/motion/reel_stage.dart';

void expectPose(Pose actual, Pose expected, {double within = 0.01}) {
  for (final MapEntry(:key, :value) in expected.entries) {
    expect(actual[key] ?? 0, closeTo(value, within), reason: key);
  }
}

void main() {
  late ManualClock clock;
  late ReelStage stage;

  setUp(() {
    clock = ManualClock();
    stage = ReelStage(clock: clock);
  });
  tearDown(() => stage.dispose());

  Map<String, Pose> posesAt(double ms) {
    stage.play(Seek(ms, play: false));
    return {
      for (final node in stage.parts.all) node.name: {...node.pose},
    };
  }

  test('at scene time 0 every part is at rest and hidden', () {
    for (final letter in stage.parts.letters) {
      expectPose(letter.pose, {'y': -160, 'rotate': -24, 'opacity': 0});
    }
    expectPose(stage.parts.bar.pose, {'scaleX': 0});
    expectPose(stage.parts.dot.pose, {'x': -320, 'opacity': 0});
  });

  test('at the end everything is in place and settled', () {
    stage.play(const Seek(Script.lengthMs, play: false));
    for (final letter in stage.parts.letters) {
      expectPose(letter.pose, {'y': 0, 'rotate': 0, 'opacity': 1}, within: 0.5);
    }
    expectPose(stage.parts.bar.pose, {'scaleX': 1});
    expectPose(stage.parts.dot.pose, {
      'x': 0,
      'y': 0,
      'opacity': 1,
    }, within: 0.5);
  });

  test('the letters come in one after another', () {
    stage.play(const Seek(Script.startMs + 200, play: false));
    final opacity = [for (final l in stage.parts.letters) l.pose['opacity']!];
    for (var i = 1; i < opacity.length; i++) {
      expect(opacity[i], lessThanOrEqualTo(opacity[i - 1]));
    }
    expect(opacity.first, greaterThan(0.5));
    expect(opacity.last, 0);
  });

  test('a landed letter wobbles, and the dot hops', () {
    stage.play(Seek(Script.letterAt(0) + Script.letterMs + 60, play: false));
    expect(stage.parts.letters[0].pose['rotate']!.abs(), greaterThan(2));
    stage.play(const Seek(Script.hopAtMs + 80, play: false));
    expect(stage.parts.dot.pose['y'], lessThan(-10));
  });

  test('any time shows the same poses, however it was reached', () {
    final direct = posesAt(1500);
    posesAt(3000);
    posesAt(200);
    expect(posesAt(1500), direct);

    // Playing there frame by frame lands on the same poses as a seek.
    stage.play(const Seek(0, play: true));
    for (var t = 0; t < 90; t++) {
      clock.step(1000 / 60);
    }
    final played = stage.timeline.time;
    final playedPoses = {
      for (final node in stage.parts.all) node.name: {...node.pose},
    };
    final seeked = posesAt(played);
    for (final name in seeked.keys) {
      expectPose(playedPoses[name]!, seeked[name]!, within: 1e-6);
    }
  });
}
