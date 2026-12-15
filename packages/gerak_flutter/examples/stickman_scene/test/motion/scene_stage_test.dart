import 'package:flutter_test/flutter_test.dart';
import 'package:stickman_scene/src/motion/scene_parts.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:stickman_scene/src/domain/scene_effect.dart';
import 'package:stickman_scene/src/domain/scene_script.dart';
import 'package:stickman_scene/src/motion/scene_cycle.dart';
import 'package:stickman_scene/src/motion/scene_stage.dart';

void expectPose(Pose actual, Pose expected, {double within = 0.01}) {
  for (final MapEntry(:key, :value) in expected.entries) {
    expect(actual[key] ?? 0, closeTo(value, within), reason: key);
  }
}

void main() {
  late ManualClock clock;
  late SceneStage stage;

  setUp(() {
    clock = ManualClock();
    stage = SceneStage(clock: clock);
  });
  tearDown(() => stage.dispose());

  void at(double ms) => stage.play(Seek(ms, play: false));

  test('at scene time 0 he stands off the left edge and the scene is bare', () {
    final parts = stage.parts;
    expectPose(parts.man.rig.pose, {'x': -50, 'y': 0, 'rotate': 0});
    for (final node in [
      parts.label1,
      parts.caption1,
      parts.portal,
      parts.leapTrail,
      parts.wipe,
      parts.scene2,
      parts.ribbon,
      parts.comet,
      ...parts.dust,
    ]) {
      expect(node.pose['opacity'], 0, reason: node.name);
    }
    expectPose(parts.curtain.pose, {'scaleX': 0, 'opacity': 1});
  });

  test('he walks towards the portal, legs swinging', () {
    final man = stage.parts.man;
    at(500);
    final x = man.rig.pose['x']!;
    expect(x, greaterThan(-50));
    expect(x, lessThan(245));
    final front = man.frontThigh.pose['rotate']!;
    final back = man.backThigh.pose['rotate']!;
    // Half a stride apart, the legs swing opposite ways.
    expect(front * back, lessThan(0));
    at(Script.crouchMs);
    expect(man.rig.pose['x'], closeTo(245, 0.5));
  });

  test('he crouches, then leaps through the portal with a full flip', () {
    final man = stage.parts.man;
    at(Script.leapMs - 10);
    expect(man.rig.pose['scaleY']!, lessThan(0.9));
    expect(man.torso.pose['rotate'], closeTo(26, 1));
    at(Script.wipeMs);
    expect(man.rig.pose['y']!, lessThan(-120));
    at(Script.landMs - 1);
    expect(man.rig.pose['x'], closeTo(landX, 2));
    expect(man.rig.pose['rotate'], closeTo(360, 0.5));
    expect(stage.parts.leapTrail.pose['draw'], closeTo(1, 0.01));
  });

  test('the portal wipes to the second scene at the top of the leap', () {
    final parts = stage.parts;
    at(Script.wipeMs + 400);
    expect(parts.wipe.pose['scale']!, greaterThan(10));
    expect(parts.scene2.pose['opacity']!, greaterThan(0.5));
    at(Script.landMs + 200);
    expectPose(parts.scene2.pose, {'opacity': 1, 'scale': 1});
    expect(parts.wipe.pose['opacity'], closeTo(0, 0.01));
    expectPose(parts.label2.pose, {'y': 0, 'opacity': 1});
  });

  test('landing squashes him and puffs dust both ways', () {
    final parts = stage.parts;
    at(Script.landMs + 60);
    expect(parts.man.rig.pose['scaleY']!, lessThan(1));
    final xs = [for (final speck in parts.dust) speck.pose['x']!];
    expect(xs.where((x) => x < landX), hasLength(SceneParts.dustCount ~/ 2));
    expect(xs.where((x) => x > landX), hasLength(SceneParts.dustCount ~/ 2));
  });

  test('on the still frame he has landed and waves, the ribbon drawn', () {
    final parts = stage.parts;
    at(Script.stillMs);
    expectPose(parts.man.rig.pose, {
      'x': landX,
      'y': 0,
      'scaleX': 1,
      'scaleY': 1,
    }, within: 0.5);
    expect(parts.man.frontUpperArm.pose['rotate'], closeTo(-145, 1));
    expectPose(parts.ribbon.pose, {'draw': 1, 'opacity': 1});
    expect(parts.comet.pose['opacity'], closeTo(0, 0.01));
    for (final speck in parts.dust) {
      expect(speck.pose['opacity'], closeTo(0, 0.01));
    }
  });

  test('the comet rides the ribbon, facing along it', () {
    final comet = stage.parts.comet;
    at(Script.traceMs + 1450 / 2);
    final mid = ribbonPath.sample(0.5);
    expectPose(comet.pose, {'x': mid.x, 'y': mid.y}, within: 3);
    expect(comet.pose['rotate'], closeTo(mid.heading, 3));
  });

  test(
    'under the full curtain every part goes back to how the cycle starts',
    () {
      final parts = stage.parts;
      at(Script.coveredMs - 10);
      expectPose(parts.curtain.pose, {'scaleX': 1, 'opacity': 1});
      at(Script.revealMs);
      for (final node in parts.all) {
        if (node == parts.curtain) continue;
        expect(node.pose['opacity'], closeTo(0, 1e-9), reason: node.name);
      }
      at(Script.cycleMs - 35);
      expect(parts.curtain.pose['opacity'], closeTo(0, 1e-9));
      at(Script.cycleMs - 1);
      expectPose(parts.curtain.pose, {'scaleX': 0, 'opacity': 1});
    },
  );

  test('a time shows the same poses played to or seeked to', () {
    stage.play(const Play());
    for (var t = 0; t < 3000; t += 16) {
      clock.step(16);
    }
    final played = {
      for (final n in stage.parts.all) n.name: {...n.pose},
    };
    at(stage.timeline.time);
    for (final node in stage.parts.all) {
      expectPose(node.pose, played[node.name]!, within: 1e-6);
    }
  });
}
