// Writes pictures to build/previews through Flutter GPU, on demand:
// `flutter test -t preview --enable-impeller --enable-flutter-gpu`. Without the GPU it skips.
@Tags(['gpu', 'preview'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene, motionScene;
import 'package:gerak_scene/gerak_scene.dart';
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/models/materials.dart';
import 'package:shop/src/models/toy_model.dart';
import 'package:shop/src/models/toys.dart';
import 'package:shop/src/motion/digger_dig.dart';
import 'package:shop/src/motion/rings_hop.dart';
import 'package:shop/src/motion/robot_march.dart';
import 'package:shop/src/motion/top_spin.dart';
import 'package:shop/src/motion/train_run.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../support/capture.dart';

/// Each toy's move, and the times in it to draw.
final _moves =
    <String, (MotionInputs Function(MotionScene<Node>), List<double>)>{
      'digger': (
        (s) => diggerDigWith(s),
        [0, 600, 1000, 1350, 1850, 2400, 2750, 3300],
      ),
      'train': (
        (s) => trainRunWith(s),
        [0, 1200, 2200, 3200, 4200, 5200, 6200, 7700],
      ),
      'top': (
        (s) => topSpinWith(s),
        [0, 280, 1200, 2200, 3000, 3700, 4100, 4600],
      ),
      'rings': (
        (s) => ringsHopWith(s),
        [0, 450, 900, 1500, 2300, 2900, 3600, 4400],
      ),
      'robot': (
        (s) => robotMarchWith(s),
        [0, 650, 1050, 1550, 2500, 3650, 4050, 4650],
      ),
    };

const _frame = Size(320, 260);

PerspectiveCamera _camera() {
  const distance = 3.6, yaw = 28 * math.pi / 180, pitch = 18 * math.pi / 180;
  final target = vm.Vector3(0, 0.6, 0);
  return PerspectiveCamera(
    position:
        target +
        vm.Vector3(
          distance * math.sin(yaw) * math.cos(pitch),
          distance * math.sin(pitch),
          -distance * math.cos(yaw) * math.cos(pitch),
        ),
    target: target,
  );
}

Node _floor() => shape(
  'floor',
  CylinderGeometry(bottomRadius: 1.1, topRadius: 1.1, height: 0.02),
  toyMaterial(0xD9CFC1, roughness: 0.9),
  at: vm.Vector3(0, -0.011, 0),
);

// Draws each toy's own move at a few times into build/previews/moves-<toy>.png, so which way each
// part turns can be seen. Specks are drawn on the app's canvas, so they are not here. Needs
// Flutter GPU:
//   flutter test --enable-impeller --enable-flutter-gpu test/models/moves_preview_test.dart
// Without it the tests skip.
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

  for (final toy in catalogue) {
    testWidgets('${toy.id} moves', (tester) async {
      if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
      tester.view.physicalSize = _frame;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final model = (await tester.runAsync(() => loadToy(toy)))!;
      final scene = Scene()..maxGpuFramesInFlight = 0;
      scene
        ..add(_floor())
        ..add(model.root);
      final clock = ManualClock();
      final engine = createEngine<Node>(clock: clock, writer: SceneWriter());
      final (motion, times) = _moves[toy.id]!;
      final inputs = motion(
        motionScene(engine, (name, _) => _nodeOf(model, name)),
      );
      inputs['play']!();

      final boundary = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: boundary,
            child: ColoredBox(
              color: const Color(0xFFF4EEE4),
              child: SceneView(scene, camera: _camera()),
            ),
          ),
        ),
      );
      final frames = <ui.Image>[];
      for (final time in times) {
        while (clock.now() < time) {
          clock.to(math.min(time, clock.now() + 1000 / 60));
        }
        frames.add(await settledImage(tester, boundary));
      }
      await tester.runAsync(() async {
        const columns = 4;
        final rows = (frames.length / columns).ceil();
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        for (final (i, frame) in frames.indexed) {
          canvas.drawImage(
            frame,
            Offset(
              (i % columns) * _frame.width,
              (i ~/ columns) * _frame.height,
            ),
            Paint(),
          );
        }
        final sheet = await recorder.endRecording().toImage(
          (_frame.width * columns).round(),
          (_frame.height * rows).round(),
        );
        final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
        File('build/previews/moves-${toy.id}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
        for (final frame in frames) {
          frame.dispose();
        }
        sheet.dispose();
      });
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}

/// The node a toy's move asks for: its root by the toy's id, a part as `'<toy> <part>'`, or a node
/// that is not drawn, for a rig's own nodes and specks.
Node _nodeOf(ToyModel model, String name) {
  if (name == model.id) return model.root;
  final prefix = '${model.id} ';
  if (name.startsWith(prefix)) {
    final part = model.parts[name.substring(prefix.length)];
    if (part != null) return part;
  }
  return Node(name: name);
}
