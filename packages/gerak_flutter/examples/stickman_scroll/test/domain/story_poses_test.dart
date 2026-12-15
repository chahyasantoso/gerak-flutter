import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart' show Pose;
import 'package:stickman_scroll/src/domain/story_poses.dart';

void main() {
  const frame = StoryFrame(1000, 800);

  final parts = <String, Pose Function(double u)>{
    'rig': (u) => rigPose(u, frame),
    'torso': torsoPose,
    'front thigh': (u) => thighPose(u, Legs.frontUpper),
    'front shin': (u) => shinPose(u, Legs.frontLower),
    'back thigh': (u) => thighPose(u, Legs.backUpper),
    'back shin': (u) => shinPose(u, Legs.backLower),
    'front arm': (u) => upperArmPose(u, Arms.front),
    'back arm': (u) => upperArmPose(u, Arms.back),
    'scarf': scarfPose,
    'progress': progressPose,
    'grid': gridPose,
    'portal': portalPose,
    'horizon': horizonPose,
    'sun': sunPose,
    'ribbon': ribbonPose,
    'comet': (u) => cometPose(u, frame),
  };

  /// The largest change of each property between neighbouring samples, with [steps] samples.
  Map<String, double> largestSteps(Pose Function(double u) pose, int steps) {
    final largest = <String, double>{};
    var last = pose(0);
    for (var i = 1; i <= steps; i++) {
      final now = pose(i / steps);
      for (final key in now.keys) {
        final step = (now[key]! - last[key]!).abs();
        if (step > (largest[key] ?? 0)) largest[key] = step;
      }
      last = now;
    }
    return largest;
  }

  test('every part moves continuously over the whole scroll, with no jump anywhere', () {
    // A continuous pose's largest step halves when the samples double; a jump stays the same size.
    for (final MapEntry(key: name, value: pose) in parts.entries) {
      final coarse = largestSteps(pose, 4000);
      final fine = largestSteps(pose, 8000);
      for (final key in coarse.keys) {
        expect(
          fine[key]!,
          lessThanOrEqualTo(coarse[key]! * 0.6 + 1e-9),
          reason: '$name.$key jumps by ${fine[key]} somewhere',
        );
      }
    }
  });

  test('the stickman walks left, crouches, flips once and lands', () {
    expect(rigPose(0, frame)['x'], closeTo(620, 1e-9));
    expect(rigPose(Beats.walkEnd, frame)['x'], closeTo(420, 1e-9));
    final crouched = rigPose(Beats.crouchEnd - 1e-9, frame);
    expect(crouched['y'], closeTo(12, 1e-3));
    expect(crouched['scaleY'], closeTo(0.82, 1e-3));
    final top = rigPose((Beats.crouchEnd + Beats.leapEnd) / 2, frame);
    expect(top['y'], lessThan(-150));
    final landed = rigPose(1, frame);
    expect(landed, {
      'x': 240,
      'y': 0,
      'rotate': -360,
      'scaleX': 1,
      'scaleY': 1,
    });
  });

  test(
    'the walk swings the legs against each other and stops before the crouch',
    () {
      const u = 0.05;
      expect(
        thighPose(u, Legs.frontUpper)['rotate'],
        closeTo(-thighPose(u, Legs.backUpper)['rotate']!, 1e-9),
      );
      expect(walkSwing(0.38, 0), 0);
    },
  );

  test(
    'the night turns to the horizon through the portal, which closes again',
    () {
      expect(horizonPose(0)['opacity'], 0);
      expect(horizonPose(0.7)['opacity'], 1);
      expect(portalPose(0.52)['opacity'], 1);
      expect(portalPose(0.7)['opacity'], 0);
      expect(sunPose(1), {'y': 0, 'scale': 1, 'opacity': 1});
    },
  );

  test('the comet rides the tip of the drawn ribbon, in view px', () {
    for (final u in [0.7, 0.8, 0.9]) {
      final drawn = ribbonPose(u)['draw']!;
      final tip = ribbon.sample(drawn);
      final comet = cometPose(u, frame);
      expect(comet['x'], closeTo(tip.x * frame.width / 1000, 1e-9));
      expect(comet['y'], closeTo(tip.y * frame.height / 600, 1e-9));
    }
    expect(cometPose(0.5, frame)['opacity'], 0);
    expect(cometPose(0.85, frame)['opacity'], 1);
    expect(cometPose(1, frame)['opacity'], 0);
  });
}
