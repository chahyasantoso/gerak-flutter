// Draws the models through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/models/joined.dart';
import 'package:shop/src/models/shelf_model.dart';
import 'package:shop/src/models/toys.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../support/capture.dart';
import '../support/shop_tests.dart';
import '../support/toys.dart';

void main() {
  final noGpu = setUpGpu();

  /// Draws [root], then again with its pieces joined, and holds the two pictures against each other;
  /// then moves [piece] a little and checks that the pieces draw by themselves again.
  Future<void> check(
    WidgetTester tester,
    Node root,
    Node piece, {
    required double far,
  }) async {
    tester.view.physicalSize = const Size(480, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scene = Scene()
      ..maxGpuFramesInFlight = 0
      ..add(root);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: boundary,
          child: ColoredBox(
            color: const Color(0xFFF4EEE4),
            child: SceneView(
              scene,
              camera: PerspectiveCamera(
                position: vm.Vector3(far * 0.4, far * 0.45, far),
                target: vm.Vector3(0, 0.4, 0),
              ),
            ),
          ),
        ),
      ),
    );
    Future<(Uint8List, int)> shown() async {
      final image = await settledImage(tester, boundary);
      final bytes = (await tester.runAsync(image.toByteData))!;
      image.dispose();
      return (
        bytes.buffer.asUint8List(),
        scene.renderStats.latest!.counters.draws,
      );
    }

    final (apart, apartDraws) = await shown();
    final pieces = JoinedPieces.of(root)!;
    expect(pieces.still, isTrue);
    final (joined, joinedDraws) = await shown();
    debugPrint('${root.name}: $apartDraws draws apart, $joinedDraws joined');
    expect(joinedDraws, lessThan(apartDraws));

    var drawn = 0, off = 0;
    for (var i = 0; i < apart.length; i += 4) {
      var most = 0;
      for (var c = 0; c < 3; c++) {
        final d = (apart[i + c] - joined[i + c]).abs();
        if (d > most) most = d;
      }
      if (apart[i] != 0xF4 || apart[i + 1] != 0xEE) drawn++;
      if (most > 6) off++;
    }
    expect(drawn, greaterThan(5000), reason: 'the model shows');
    expect(off, lessThan(drawn * 0.002), reason: 'joined, it looks the same');

    final was = piece.localTransform.clone();
    piece.localTransform = vm.Matrix4.translationValues(0, 0.2, 0) * was;
    pieces.update();
    expect(pieces.still, isFalse);
    expect((await shown()).$2, apartDraws);

    piece.localTransform = was;
    pieces.update();
    expect(pieces.still, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  }

  for (final (id, part) in [('digger', 'boom'), ('robot', 'head')]) {
    testWidgets('the $id draws as one until a part moves', (tester) async {
      if (noGpu() case final missing?) {
        return markTestSkipped('needs Flutter GPU: $missing');
      }
      final model = (await tester.runAsync(
        () => loadToy(toyById(id), bundle: DiskBundle()),
      ))!;
      await check(tester, model.root, model.parts[part]!, far: 2.4);
    });
  }

  testWidgets('the shelf and its presents draw as one until one hops', (
    tester,
  ) async {
    if (noGpu() case final missing?) {
      return markTestSkipped('needs Flutter GPU: $missing');
    }
    final shelf = (await tester.runAsync(
      () => loadShelf(bundle: DiskBundle()),
    ))!;
    await check(tester, shelf.root, shelf.presents['present 0 big']!, far: 9);
  });
}
