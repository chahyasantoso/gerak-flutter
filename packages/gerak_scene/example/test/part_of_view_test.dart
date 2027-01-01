import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'support/capture.dart';

// This draws real frames through Flutter GPU: run with
// `flutter test --enable-impeller --enable-flutter-gpu`. Without it, it skips.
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

  testWidgets('a part of a view shows what the whole view showed there', (
    tester,
  ) async {
    if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
    const view = Size(600, 400);
    tester.view.physicalSize = view;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // A test's fake time never lets the GPU report a frame done, so a paced scene would keep
    // showing an old frame; with pacing off it draws every frame.
    final scene = Scene()
      ..maxGpuFramesInFlight = 0
      ..antiAliasingMode = AntiAliasingMode.none;
    addTearDown(scene.dispose);
    for (final (at, color) in [
      (vm.Vector3(-1.2, .3, 0), vm.Vector4(1, .2, .1, 1)),
      (vm.Vector3(.9, -.4, 1), vm.Vector4(.1, .8, .3, 1)),
      (vm.Vector3(.4, .9, -1), vm.Vector4(.2, .3, 1, 1)),
    ]) {
      scene.add(
        Node(
          localTransform: vm.Matrix4.translation(at)..rotateY(.5),
          mesh: Mesh(
            CuboidGeometry(vm.Vector3(1, .6, 1)),
            UnlitMaterial()..baseColorFactor = color,
          ),
        ),
      );
    }
    final camera = PerspectiveCamera(
      position: vm.Vector3(1, 1.5, 6),
      target: vm.Vector3.zero(),
    );
    final boundary = GlobalKey();

    /// The dots in [area] of a page on which [at] shows the scene as [camera] sees it.
    Future<List<int>> dots(Rect at, Camera camera, {required Rect area}) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: boundary,
            child: ColoredBox(
              color: const Color(0xff000000),
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: at,
                    child: SceneView(scene, camera: camera),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final image = await settledImage(tester, boundary);
      final bytes = (await tester.runAsync(image.toByteData))!;
      final width = image.width;
      image.dispose();
      final page = Uint32List.view(bytes.buffer);
      return [
        for (var y = area.top.round(); y < area.bottom.round(); y++)
          for (var x = area.left.round(); x < area.right.round(); x++)
            page[y * width + x],
      ];
    }

    final part = partInWholeDots(
      const Rect.fromLTWH(170.4, 90.7, 240, 180),
      pixelRatio: 1,
    );
    final whole = await dots(Offset.zero & view, camera, area: part);
    final alone = await dots(
      part,
      cameraOnPart(camera, view: view, part: part),
      area: part,
    );

    expect(whole.toSet().length, greaterThanOrEqualTo(4), reason: 'it shows');
    // An edge that runs through the middle of a dot may fall on either side of it, so what a dot
    // shows may be next to it in the other picture, and no further.
    final width = part.width.round();
    final off = [
      for (var i = 0; i < whole.length; i++)
        if (![
          for (final row in [-width, 0, width])
            for (final beside in [-1, 0, 1])
              whole.elementAtOrNull(math.max(0, i + row + beside)),
        ].nonNulls.any((color) => _isAlike(color, alone[i])))
          (i % width, i ~/ width),
    ];
    expect(off, isEmpty);
  });
}

/// Whether two colours are the same but for how they were rounded.
bool _isAlike(int a, int b) => [
  for (final shift in [0, 8, 16, 24])
    ((a >> shift & 0xff) - (b >> shift & 0xff)).abs(),
].every((step) => step <= 1);
