import 'package:bang_motion/src/domain/bumper_effect.dart';
import 'package:bang_motion/src/domain/bumper_script.dart';
import 'package:bang_motion/src/motion/bumper_stage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

void expectPose(Pose actual, Pose expected, {double within = 0.01}) {
  for (final MapEntry(:key, :value) in expected.entries) {
    expect(actual[key] ?? 0, closeTo(value, within), reason: key);
  }
}

void main() {
  late ManualClock clock;
  late BumperStage stage;

  setUp(() {
    clock = ManualClock();
    stage = BumperStage(clock: clock);
  });
  tearDown(() => stage.dispose());

  test('at scene time 0 every part is at rest and hidden', () {
    final parts = stage.parts;
    expectPose(parts.scene.pose, {'scale': 1.08, 'y': 12, 'opacity': 1});
    expectPose(parts.badge.pose, {'y': -28, 'opacity': 0});
    for (final letter in parts.letters) {
      expectPose(letter.pose, {'y': -110, 'rotate': -18, 'opacity': 0});
    }
    expectPose(parts.bar.pose, {'scaleX': 0});
    expectPose(parts.dot.pose, {'scale': 0, 'opacity': 0});
    for (final pill in parts.pills) {
      expectPose(pill.pose, {'y': 36, 'opacity': 0});
    }
  });

  test('on the still frame everything is in and settled', () {
    stage.play(const Seek(Script.stillMs, play: false));
    final parts = stage.parts;
    expectPose(parts.scene.pose, {'scale': 1, 'y': 0, 'opacity': 1});
    expectPose(parts.badge.pose, {'y': 0, 'opacity': 1}, within: 0.1);
    for (final letter in parts.letters) {
      expectPose(letter.pose, {
        'y': 0,
        'scale': 1,
        'opacity': 1,
        'rotate': 0,
      }, within: 0.5);
    }
    expectPose(parts.bar.pose, {'scaleX': 1, 'opacity': 1});
    expectPose(parts.dot.pose, {
      'x': 430,
      'scale': 1,
      'opacity': 1,
    }, within: 0.5);
    for (final pill in parts.pills) {
      expectPose(pill.pose, {'y': 0, 'scale': 1, 'opacity': 1});
    }
  });

  test('the letters arc in one after another', () {
    stage.play(const Seek(Script.startMs + 300, play: false));
    final opacity = [for (final l in stage.parts.letters) l.pose['opacity']!];
    for (var i = 1; i < opacity.length; i++) {
      expect(opacity[i], lessThanOrEqualTo(opacity[i - 1]));
    }
    expect(opacity.first, greaterThan(0.5));
    expect(opacity.last, 0);
  });

  test('a landed letter wobbles on its settle kick', () {
    stage.play(Seek(Script.letterAt(0) + 540 + 60, play: false));
    expect(stage.parts.letters[0].pose['rotate']!.abs(), greaterThan(2));
  });

  test('the cycle ends with every part hidden, ready for the loop', () {
    stage.play(const Seek(Script.cycleMs, play: false));
    final parts = stage.parts;
    expect(parts.scene.pose['opacity'], closeTo(0, 1e-9));
    for (final node in [
      parts.badge,
      ...parts.letters,
      parts.bar,
      parts.dot,
      ...parts.pills,
    ]) {
      expect(node.pose['opacity'], closeTo(0, 1e-9), reason: node.name);
    }
  });

  test('a time shows the same poses played to or seeked to', () {
    stage.play(const Play());
    for (var t = 0; t < 2000; t += 16) {
      clock.step(16);
    }
    final played = {
      for (final n in stage.parts.all) n.name: {...n.pose},
    };
    final at = stage.timeline.time;
    stage.play(Seek(at, play: false));
    for (final node in stage.parts.all) {
      expectPose(node.pose, played[node.name]!, within: 1e-6);
    }
  });

  test('pause holds the time, and play goes on from it', () {
    final heard = <(double, bool)>[];
    stage.listen((ms, playing) => heard.add((ms, playing)));
    stage.play(const Play());
    clock.step(500);
    stage.play(const Pause());
    final held = stage.timeline.time;
    clock.step(500);
    expect(stage.timeline.time, held);
    expect(heard.last.$2, isFalse);
    stage.play(const Play());
    clock.step(100);
    expect(stage.timeline.time, closeTo(held + 100, 1e-6));
  });
}
