import 'package:arm/app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameClock;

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

  final boundary = GlobalKey();
  var elapsed = 0.0;

  /// The pixels that are not the page's dark background.
  Future<Set<int>> litPixels(WidgetTester tester) async {
    final lit = <int>{};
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

  testWidgets('the arm loads, draws, and reaches somewhere else for a spot', (
    tester,
  ) async {
    if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: ArmApp(
            clock: FrameClock(now: () => elapsed),
            initialize: () async {},
            scene: Scene()..maxGpuFramesInFlight = 0,
          ),
        ),
      );
      // The model is read from the asset bundle in real time.
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await run(tester, 2000);
    final front = await litPixels(tester);
    expect(front.length, greaterThan(8000), reason: 'the arm should draw');

    await tester.tap(find.byKey(const ValueKey<String>('spot overhead')));
    await run(tester, 2500);
    final overhead = await litPixels(tester);
    final moved =
        front.difference(overhead).length + overhead.difference(front).length;
    expect(moved, greaterThan(5000), reason: 'the arm should reach up');

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
