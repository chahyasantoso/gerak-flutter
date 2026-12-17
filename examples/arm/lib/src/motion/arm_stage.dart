import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_scene/scene.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/rig.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../domain/arm_effect.dart';
import '../domain/spot.dart';
import 'arm_motion.dart';

/// The arm's bones, as the model has them: each along its parent's x at rest.
const armJoints = [
  Joint(name: 'upper', length: 2.0, rest: 0),
  Joint(name: 'lower', parent: 'upper', length: 1.6, rest: 0),
  Joint(name: 'hand', parent: 'lower', length: 0.6, rest: 0),
];

/// The ball's radius, in the model's units.
const ballRadius = 0.3;

/// The chain the IK solves: the forearm counted out to the fingertip, since the hand lines up
/// with it at rest. The IK then puts the fingertip, not the wrist, on the point it reaches for.
/// Only the joints' turns reach the model, so the longer forearm changes nothing else.
final reachJoints = [
  armJoints[0],
  Joint(
    name: 'lower',
    parent: 'upper',
    length: armJoints[1].length + armJoints[2].length,
    rest: 0,
  ),
  armJoints[2],
];

/// Where the fingertip should touch a ball at [ball]: on its surface, on the side facing the
/// shoulder (the plane's origin). A ball on the shoulder itself gives its centre.
Map<String, double> contactPoint(Map<String, double> ball) {
  final x = ball['x'] ?? 0;
  final y = ball['y'] ?? 0;
  final distance = math.sqrt(x * x + y * y);
  if (distance < 1e-9) return {'x': x, 'y': y};
  final k = math.max(distance - ballRadius, 0.0) / distance;
  return {'x': x * k, 'y': y * k};
}

/// Reads the arm model from the app's assets.
Future<Node> loadArmModel() async {
  final bytes = await rootBundle.load('assets/arm.glb');
  return Node.fromGlbBytes(bytes.buffer.asUint8List());
}

/// The gerak side of the demo: a flutter_scene [Scene] with a skinned arm on a pedestal and a
/// ball. The ball is a gerak element; the arm's joints follow a gerak [rig] whose two-bone IK
/// puts the fingertip on the ball's near side every frame, and whose hand joint sways on the driver's `hand` key.
final class ArmStage extends ChangeNotifier implements ArmMotion {
  final Clock clock;
  final Scene scene;
  final SceneWriter writer = SceneWriter();
  late final Engine<Node> engine;

  /// The arm's plane in the world; the rig, the ball and the model all work in it.
  final Node plane = Node(name: 'arm plane')
    ..position = vm.Vector3(-1.4, 0.4, 0);
  final Node ball = Node(name: 'ball');
  late final Node arm;

  Element<Node>? _ball;
  Element<Node>? _driver;
  Element<Node>? _contact;
  RigSkeleton? _skeleton;
  bool _wandering = false;
  bool _loaded = false;
  final Future<void> Function() _initialize;
  final Future<Node> Function() _loadModel;

  /// [initialize] readies the 3D engine and [loadModel] reads the arm; flutter_scene's own and
  /// the app's asset by default.
  ArmStage({
    required this.clock,
    Scene? scene,
    Future<void> Function()? initialize,
    Future<Node> Function()? loadModel,
  }) : scene = scene ?? Scene(),
       _initialize = initialize ?? Scene.initializeStaticResources,
       _loadModel = loadModel ?? loadArmModel {
    engine = createEngine(clock: clock, writer: writer);
  }

  bool get loaded => _loaded;

  /// The rig and joint elements once the arm has appeared.
  RigSkeleton? get skeleton => _skeleton;

  /// Where the wrist joint is in the world.
  vm.Vector3 get wrist => _world(jointNamed(arm, 'hand'));

  /// Where the fingertip is in the world: the hand joint's end, along its own x.
  vm.Vector3 get fingertip => jointNamed(
    arm,
    'hand',
  ).globalTransform.transformed3(vm.Vector3(armJoints[2].length, 0, 0));

  /// Where the ball's centre is in the world.
  vm.Vector3 get ballCentre => _world(ball);

  @override
  Future<void> load() async {
    if (_loaded) return;
    await _initialize();
    arm = await _loadModel();
    ball.mesh = Mesh(
      SphereGeometry(radius: ballRadius),
      PhysicallyBasedMaterial()
        ..baseColorFactor = vm.Vector4(0.36, 0.7, 0.95, 1)
        ..roughnessFactor = 0.3
        ..metallicFactor = 0.0,
    );
    final pedestal = Node(
      name: 'pedestal',
      mesh: Mesh(
        CylinderGeometry(bottomRadius: 0.7, topRadius: 0.45, height: 1.2),
        PhysicallyBasedMaterial()
          ..baseColorFactor = vm.Vector4(0.3, 0.33, 0.4, 1)
          ..roughnessFactor = 0.7
          ..metallicFactor = 0.0,
      ),
    )..position = vm.Vector3(0, -0.75, 0);
    ball.visible = false;
    plane
      ..add(pedestal)
      ..add(arm)
      ..add(ball);
    scene.add(plane);
    _loaded = true;
    notifyListeners();
  }

  @override
  void play(ArmEffect effect) {
    if (!_loaded) return;
    switch (effect) {
      case Unchanged():
        return;
      case Appear(:final spot):
        _appear(spot);
      case MoveTo(:final spot):
        _moveTo(spot.pose);
      case MoveToPoint(:final x, :final y):
        _moveTo({'x': x, 'y': y});
      case StartWander():
        _wander();
    }
  }

  void _appear(Spot spot) {
    ball.visible = true;
    final ballEl = _ball = engine.element(ball, {...spot.pose, 'scale': 0});
    ballEl.run(
      springTo,
      const SpringToParams(to: {'scale': 1}, stiffness: 180, damping: 14),
    );
    final driver = _driver = engine.element(Node(name: 'arm driver'), const {
      'x': 0,
      'y': 0,
      'rotate': 0,
      'hand': 0,
    });
    driver.lane('grab', mode: LaneMode.add, order: 1);
    driver.run(oscillate, const OscillateParams(by: {'hand': 6}, ms: 1600));
    final contact = _contact = engine.derive(Node(name: 'contact'), [
      ballEl,
    ], (poses) => contactPoint(poses[0]));
    _skeleton = rigSkeleton(
      engine,
      driver,
      RigSpec(
        joints: reachJoints,
        ik: TwoBoneIk(
          upper: 'upper',
          lower: 'lower',
          target: IkTarget.element(contact),
          bend: Bend.ccw,
        ),
      ),
      (name) => jointNamed(arm, name),
    );
  }

  void _moveTo(Map<String, double> pose) {
    final ballEl = _ball;
    if (ballEl == null) return;
    if (_wandering) {
      ballEl
        ..release('wanderX', ms: 500)
        ..release('wanderY', ms: 500);
      _wandering = false;
    }
    ballEl.run(springTo, SpringToParams(to: pose, stiffness: 90, damping: 13));
    _driver?.run(
      kick,
      const KickParams(speed: {'hand': 500}, stiffness: 70, damping: 8),
      lane: 'grab',
    );
  }

  void _wander() {
    final ballEl = _ball;
    if (ballEl == null) return;
    _wandering = true;
    ballEl
      ..run(
        springTo,
        const SpringToParams(to: wanderCenter, stiffness: 60, damping: 14),
      )
      ..lane('wanderX', mode: LaneMode.add, order: 1)
      ..lane('wanderY', mode: LaneMode.add, order: 2)
      ..run(
        oscillate,
        OscillateParams(by: {'x': wanderSwing['x']!}, ms: 4300),
        lane: 'wanderX',
      )
      ..run(
        oscillate,
        OscillateParams(by: {'y': wanderSwing['y']!}, ms: 2900, phase: 0.25),
        lane: 'wanderY',
      );
  }

  vm.Vector3 _world(Node node) =>
      node.globalTransform.transformed3(vm.Vector3.zero());

  /// Takes every element out, so the engine stops asking for frames.
  @override
  void dispose() {
    _skeleton?.remove();
    _contact?.remove();
    _driver?.remove();
    _ball?.remove();
    super.dispose();
  }
}
