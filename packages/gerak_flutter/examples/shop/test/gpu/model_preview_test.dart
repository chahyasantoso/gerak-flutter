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
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/models/materials.dart';
import 'package:shop/src/models/toy_model.dart';
import 'package:shop/src/models/toys.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../support/capture.dart';

/// One picture of a toy: a camera that orbits the toy, [yaw] degrees round from the front towards
/// its right side and [pitch] degrees up, and whether the parts are exploded or the hotspots shown.
typedef _View = ({
  String name,
  double yaw,
  double pitch,
  bool exploded,
  bool hotspots,
});

const _views = <_View>[
  (name: 'front', yaw: 0, pitch: 10, exploded: false, hotspots: false),
  (name: 'three-quarter', yaw: 35, pitch: 22, exploded: false, hotspots: false),
  (name: 'side', yaw: 90, pitch: 5, exploded: false, hotspots: false),
  (name: 'back', yaw: 215, pitch: 22, exploded: false, hotspots: false),
  (name: 'top', yaw: 0, pitch: 70, exploded: false, hotspots: false),
  (name: 'hotspots', yaw: 35, pitch: 22, exploded: false, hotspots: true),
  (name: 'exploded', yaw: 35, pitch: 22, exploded: true, hotspots: false),
];

PerspectiveCamera _cameraFor(_View view) {
  const distance = 3.2;
  final target = vm.Vector3(0, 0.55, 0);
  final yaw = view.yaw * math.pi / 180;
  final pitch = view.pitch * math.pi / 180;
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

/// Moves each exploded part by its offset: `x`, `y`, `z` and `rotate` (about z) only.
void _explode(ToyModel model) {
  for (final MapEntry(key: name, value: pose) in model.exploded.entries) {
    final part = model.parts[name]!;
    part.position =
        part.position +
        vm.Vector3(pose['x'] ?? 0, pose['y'] ?? 0, pose['z'] ?? 0);
    final turn = pose['rotate'];
    if (turn != null) {
      part.rotation = part.rotation * turnAbout(vm.Vector3(0, 0, 1), turn);
    }
  }
}

/// A small red ball on each hotspot.
void _markHotspots(ToyModel model) {
  for (final hotspot in model.hotspots) {
    model.parts[hotspot.part]!.add(
      shape(
        'hotspot ${hotspot.label}',
        SphereGeometry(radius: 0.035),
        toyMaterial(0xFF1744, roughness: 0.3),
        at: hotspot.at,
      ),
    );
  }
}

/// A floor disc a little larger than the toy's box.
Node _floor() => shape(
  'floor',
  CylinderGeometry(bottomRadius: 1.1, topRadius: 1.1, height: 0.02),
  toyMaterial(0xD9CFC1, roughness: 0.9),
  at: vm.Vector3(0, -0.011, 0),
);

// Renders every toy from several sides into build/previews/<toy>-<view>.png, so a model can be
// looked at while it is built. Needs Flutter GPU:
//   flutter test --enable-impeller --enable-flutter-gpu test/models/model_preview_test.dart --plain-name digger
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
    for (final view in _views) {
      testWidgets('${toy.id} ${view.name}', (tester) async {
        if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
        tester.view.physicalSize = const Size(640, 480);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final model = (await tester.runAsync(() => loadToy(toy)))!;
        if (view.exploded) _explode(model);
        if (view.hotspots) _markHotspots(model);
        final scene = Scene()..maxGpuFramesInFlight = 0;
        scene
          ..add(_floor())
          ..add(model.root);

        final boundary = GlobalKey();
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: boundary,
              child: ColoredBox(
                color: const Color(0xFFF4EEE4),
                child: SceneView(scene, camera: _cameraFor(view)),
              ),
            ),
          ),
        );
        final image = await settledImage(tester, boundary);
        await tester.runAsync(() async {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/previews/${toy.id}-${view.name}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
