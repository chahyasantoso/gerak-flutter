import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/rig.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// An arm along +x: upper (2.0) from the origin, lower (1.6), hand (0.6), as a skinned model has.
Node armature() {
  final hand = Node(name: 'hand')..position = vm.Vector3(1.6, 0, 0);
  final lower = Node(name: 'lower')
    ..position = vm.Vector3(2, 0, 0)
    ..add(hand);
  final upper = Node(name: 'upper')..add(lower);
  return Node(name: 'arm')..add(upper);
}

/// Where [node]'s own point [local] is in the world.
vm.Vector3 worldOf(Node node, [vm.Vector3? local]) =>
    node.globalTransform.transformed3(local ?? vm.Vector3.zero());

void expectAt(vm.Vector3 actual, double x, double y) {
  expect(actual.x, closeTo(x, 1e-4));
  expect(actual.y, closeTo(y, 1e-4));
  expect(actual.z, closeTo(0, 1e-4));
}

void main() {
  late ManualClock clock;
  late SceneWriter writer;
  late Engine<Node> engine;
  late Node arm;

  setUp(() {
    clock = ManualClock();
    writer = SceneWriter();
    engine = createEngine(clock: clock, writer: writer);
    arm = armature();
  });

  RigSpec<Node> spec({TwoBoneIk<Node>? ik}) => RigSpec(
    joints: const [
      Joint(name: 'upper', length: 2, rest: 0),
      Joint(name: 'lower', parent: 'upper', length: 1.6, rest: 0),
      Joint(name: 'hand', parent: 'lower', length: 0.6, rest: 0),
    ],
    ik: ik,
  );

  void expectMatchesRig(RigSkeleton skeleton) {
    final rigUpper = skeleton.rig['upper']!;
    final rigLower = skeleton.rig['lower']!;
    final rigHand = skeleton.rig['hand']!;
    Pose pose(Element<Node> e) => writer.poseOf(e.node)!;
    // Each joint node sits where the chain's bone before it ends, and the hand's tip where the
    // chain ends.
    expectAt(
      worldOf(jointNamed(arm, 'lower')),
      pose(rigUpper)['x']!,
      pose(rigUpper)['y']!,
    );
    expectAt(
      worldOf(jointNamed(arm, 'hand')),
      pose(rigLower)['x']!,
      pose(rigLower)['y']!,
    );
    expectAt(
      worldOf(jointNamed(arm, 'hand'), vm.Vector3(0.6, 0, 0)),
      pose(rigHand)['x']!,
      pose(rigHand)['y']!,
    );
  }

  test('joint nodes follow a chain turned by driver keys', () {
    final driver = engine.element(Node(name: 'driver'), const {
      'x': 0,
      'y': 0,
      'rotate': 0,
      'upper': 0,
      'lower': 0,
      'hand': 0,
    });
    final skeleton = rigSkeleton(
      engine,
      driver,
      spec(),
      (name) => jointNamed(arm, name),
    );
    driver.run(
      easeTo,
      const EaseToParams(to: {'upper': 50, 'lower': -70, 'hand': 35}, ms: 300),
    );
    clock.step(150);
    expectMatchesRig(skeleton);
    clock.step(400);
    expectMatchesRig(skeleton);
    expect(
      writer.poseOf(skeleton.rig['hand']!.node)!['rotate'],
      closeTo(15, 1e-9),
    );
  });

  test(
    'two-bone IK reaches a moving target, and the root follows the driver',
    () {
      final target = engine.element(Node(name: 'ball'), const {
        'x': 2.5,
        'y': -1.2,
      });
      final driver = engine.element(Node(name: 'driver'), const {
        'x': 0,
        'y': 0,
        'rotate': 0,
        'hand': 0,
      });
      final skeleton = rigSkeleton(
        engine,
        driver,
        spec(
          ik: TwoBoneIk(
            upper: 'upper',
            lower: 'lower',
            target: IkTarget.element(target),
            bend: Bend.ccw,
          ),
        ),
        (name) => jointNamed(arm, name),
      );
      clock.step(16);
      expectMatchesRig(skeleton);
      // The wrist is on the target.
      expectAt(worldOf(jointNamed(arm, 'hand')), 2.5, -1.2);

      target.run(springTo, const SpringToParams(to: {'x': 0.8, 'y': 2.6}));
      driver.run(easeTo, const EaseToParams(to: {'x': 0.3, 'y': 0.2}, ms: 200));
      for (var i = 0; i < 240; i++) {
        clock.step(1000 / 60);
      }
      expectMatchesRig(skeleton);
      expectAt(worldOf(jointNamed(arm, 'upper')), 0.3, 0.2);
      expectAt(worldOf(jointNamed(arm, 'hand')), 0.8, 2.6);
    },
  );

  test('rest angles are taken off a bone that is bent at rest', () {
    // The same arm with its lower bone bent 30 degrees at rest.
    final lower = jointNamed(arm, 'lower');
    lower.rotation = vm.Quaternion.axisAngle(
      vm.Vector3(0, 0, 1),
      30 * 3.141592653589793 / 180,
    );
    final driver = engine.element(Node(name: 'driver'), const {
      'x': 0,
      'y': 0,
      'rotate': 0,
      'upper': 20,
      'lower': 10,
      'hand': 0,
    });
    final skeleton = rigSkeleton(
      engine,
      driver,
      spec(),
      (name) => jointNamed(arm, name),
      rest: const {'lower': 30},
    );
    clock.step(16);
    expectMatchesRig(skeleton);
  });

  test('remove takes every element out, and a missing joint is named', () {
    final driver = engine.element(Node(name: 'driver'), const {
      'x': 0,
      'y': 0,
      'rotate': 0,
    });
    final skeleton = rigSkeleton(
      engine,
      driver,
      spec(),
      (name) => jointNamed(arm, name),
    );
    clock.step(16);
    skeleton.remove();
    driver.remove();
    clock.step(16);
    expect(writer.written, isEmpty);
    expect(
      () => jointNamed(arm, 'thumb'),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('"thumb"'),
        ),
      ),
    );
  });
}
