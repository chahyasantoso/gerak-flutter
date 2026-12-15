import 'package:arm/src/domain/arm_effect.dart';
import 'package:arm/src/domain/spot.dart';
import 'package:arm/src/motion/arm_stage.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:vector_math/vector_math.dart' as vm;

// The model's geometry goes to the GPU: run with
// `flutter test --enable-impeller --enable-flutter-gpu`. Without it these skip.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Object? noGpu;
  setUpAll(() async {
    try {
      await Scene.initializeStaticResources();
    } catch (error) {
      noGpu = error;
    }
  });

  late ManualClock clock;
  late ArmStage stage;

  Future<void> loaded() async {
    clock = ManualClock();
    stage = ArmStage(clock: clock, initialize: () async {});
    await stage.load();
  }

  void run(double ms) {
    for (var t = 0.0; t < ms; t += 1000 / 60) {
      clock.step(1000 / 60);
    }
  }

  /// The ball's centre in the arm's plane.
  vm.Vector3 plane(double x, double y) =>
      stage.plane.globalTransform.transformed3(vm.Vector3(x, y, 0));
  vm.Vector3 inPlane(Spot spot) => plane(spot.x, spot.y);

  void expectNear(
    vm.Vector3 actual,
    vm.Vector3 expected, {
    double within = 1e-3,
  }) {
    expect(
      (actual - expected).length,
      lessThan(within),
      reason: '$actual vs $expected',
    );
  }

  test('the model has the three joints the rig names, on one skin', () async {
    if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
    await loaded();
    Iterable<Node> all(Node node) sync* {
      yield node;
      for (final child in node.children) {
        yield* all(child);
      }
    }

    final skinned = [for (final node in all(stage.arm)) ?node.skin];
    expect(skinned, hasLength(1));
    expect(skinned.single.joints.map((j) => j!.name), [
      'upper',
      'lower',
      'hand',
    ]);
  });

  test('the wrist reaches the ball at each spot and a tapped point, and follows it as it wanders', () async {
    if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
    await loaded();
    stage.play(const Appear(Spot.front));
    run(100);
    expectNear(stage.wrist, inPlane(Spot.front));
    for (final spot in [Spot.overhead, Spot.behind, Spot.far]) {
      stage.play(MoveTo(spot));
      run(2500);
      expectNear(stage.ballCentre, inPlane(spot), within: 1e-2);
      expectNear(stage.wrist, stage.ballCentre);
    }
    stage.play(const StartWander());
    for (var i = 0; i < 6; i++) {
      run(700);
      expectNear(stage.wrist, stage.ballCentre);
    }
    stage.play(const MoveToPoint(-0.5, 3.1));
    run(2500);
    expectNear(stage.ballCentre, plane(-0.5, 3.1), within: 1e-2);
    expectNear(stage.wrist, stage.ballCentre);
    stage.play(const MoveTo(Spot.front));
    run(3000);
    expectNear(stage.ballCentre, inPlane(Spot.front), within: 1e-2);
    stage.dispose();
    run(20);
    expect([for (final n in stage.writer.written) n.name], isEmpty);
  });
}
