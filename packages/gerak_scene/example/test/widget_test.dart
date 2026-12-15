import 'dart:io';

import 'package:blocks/app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameClock;
import 'package:gerak_flutter/testing.dart';

import 'support/capture.dart';

// These draw real frames through Flutter GPU: run with
// `flutter test --enable-impeller --enable-flutter-gpu`. Without it they skip.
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

  // A test's fake time never lets the GPU report a frame done, so a paced scene would keep showing
  // an old frame; with pacing off it draws every frame.
  Scene unpaced() => Scene()..maxGpuFramesInFlight = 0;

  final boundary = GlobalKey();
  // The engine reads the test's own time, so a pump of 16 ms moves the motion 16 ms.
  var elapsed = 0.0;
  Widget app() => RepaintBoundary(
    key: boundary,
    child: BlocksApp(
      clock: FrameClock(now: () => elapsed),
      initialize: () async {},
      scene: unpaced(),
    ),
  );

  /// The pixels that are not the page's dark background.
  Future<List<int>> litPixels(WidgetTester tester) async {
    final lit = <int>[];
    final image = await settledImage(tester, boundary);
    await tester.runAsync(() async {
      final bytes = (await image.toByteData())!.buffer.asUint8List();
      for (var i = 0; i < bytes.length; i += 4) {
        if (bytes[i] + bytes[i + 1] + bytes[i + 2] > 3 * 60) lit.add(i ~/ 4);
      }
      image.dispose();
    });
    return lit;
  }

  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 16) {
      elapsed += 16;
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('the blocks fall in and draw, and a layout button moves them', (
    tester,
  ) async {
    if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());
    await run(tester, 3000);
    final ring = (await litPixels(tester)).toSet();
    expect(
      ring.length,
      greaterThan(5000),
      reason: 'the blocks should cover part of the view',
    );

    await tester.tap(find.byKey(const ValueKey<String>('layout tower')));
    await run(tester, 3000);
    final tower = (await litPixels(tester)).toSet();
    expect(find.text('Tower'), findsOneWidget);
    final moved = ring.difference(tower).length + tower.difference(ring).length;
    expect(
      moved,
      greaterThan(5000),
      reason: 'the tower should draw somewhere else',
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a reel of the fall renders the same twice', (tester) async {
    if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
    final out = Directory.systemTemp.createTempSync('blocks_reel');
    final report = await renderReel(
      tester,
      () => BlocksApp(initialize: () async {}, scene: unpaced()),
      ms: 1500,
      fps: 20,
      out: out.path,
      verify: true,
      sheet: '${out.path}/sheet.png',
      sheetFrames: 8,
    );
    expect(report.errors, isEmpty);
    expect(report.same, isTrue, reason: report.differences.join('\n'));
    final sheet = Platform.environment['BLOCKS_SHEET'];
    if (sheet != null) File(report.sheet!).copySync(sheet);
  });
}
