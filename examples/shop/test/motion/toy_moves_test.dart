import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene, motionScene;
import 'package:shop/src/motion/digger_dig.dart';
import 'package:shop/src/motion/festive_lights.dart';
import 'package:shop/src/motion/rings_hop.dart';
import 'package:shop/src/motion/robot_march.dart';
import 'package:shop/src/motion/top_spin.dart';
import 'package:shop/src/motion/train_run.dart';

/// A motion run on a manual clock, its nodes plain names; each name's last pose is kept.
final class _Run {
  final clock = ManualClock();
  late final CollectingWriter<String> writer = CollectingWriter(clock);
  late final Engine<String> engine = createEngine(clock: clock, writer: writer);
  late final MotionInputs inputs;

  _Run(MotionInputs Function(MotionScene<String> scene) motion) {
    inputs = motion(motionScene(engine, (name, _) => name));
  }

  void runFor(double ms) {
    final end = clock.now() + ms;
    while (clock.now() < end) {
      clock.step(1000 / 60);
    }
  }

  Pose last(String node) =>
      writer.writes.lastWhere((write) => write.node == node).pose;
}

void main() {
  test('the digger rests as modelled, digs and comes back to rest', () {
    final run = _Run((scene) => diggerDigWith(scene));
    run.runFor(50);
    // The IK bends the arm the way the model is built: at rest no joint turns from its rest.
    for (final joint in ['digger boom', 'digger stick', 'digger bucket']) {
      expect(run.last(joint)['rotate'], closeTo(0, 1e-6), reason: joint);
    }
    run.inputs['play']!();
    run.runFor(digMs / 2);
    expect(run.last('digger body')['rotateY'], isNot(closeTo(0, 1)));
    expect(run.last('digger stick')['rotate'], isNot(closeTo(0, 1)));
    run.runFor(digMs / 2 + 200);
    for (final joint in ['digger boom', 'digger stick', 'digger bucket']) {
      expect(run.last(joint)['rotate'], closeTo(0, 1e-3), reason: joint);
    }
    expect(run.last('digger body')['rotateY'], closeTo(0, 1e-3));
  });

  test('every toy comes back to rest after its move', () {
    final moves =
        <
          String,
          (MotionInputs Function(MotionScene<String>), double, List<String>)
        >{
          'train': (
            (s) => trainRunWith(s),
            trainStartMs + trainRunMs,
            ['train engine'],
          ),
          'rings': (
            (s) => ringsHopWith(s),
            ringsHopMs,
            ['rings ring 0', 'rings ring 4', 'rings cap'],
          ),
          'robot': (
            (s) => robotMarchWith(s),
            robotMarchMs,
            ['robot body', 'robot armR', 'robot legL'],
          ),
          'top': ((s) => topSpinWith(s), topSpinMs, ['top body']),
        };
    for (final MapEntry(key: id, value: (motion, ms, nodes)) in moves.entries) {
      final run = _Run(motion);
      run.inputs['play']!();
      run.runFor(ms + 1500);
      for (final node in nodes) {
        final pose = run.last(node);
        for (final key in ['x', 'y', 'z', 'rotate', 'rotateX']) {
          // A spring's last wobble may still be a hundredth of a degree out.
          expect(pose[key] ?? 0, closeTo(0, 0.01), reason: '$id: $node $key');
        }
        expect(
          (pose['rotateY'] ?? 0) % 360,
          closeTo(0, 1e-3),
          reason: '$id: $node rotateY',
        );
      }
    }
  });

  test('the tree shakes and settles', () {
    final run = _Run((scene) => festiveLightsWith(scene));
    run.inputs['shake']!();
    run.runFor(140);
    expect(run.last('tree')['rotate']!.abs(), greaterThan(1));
    run.runFor(4000);
    expect(run.last('tree')['rotate'], closeTo(0, 0.05));
    expect(run.last(presentNames.last)['y'], closeTo(0, 1e-6));
  });
}
