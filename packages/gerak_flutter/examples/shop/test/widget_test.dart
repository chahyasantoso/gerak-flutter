import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:shop/app.dart';
import 'package:shop/src/models/shop_models.dart';

import 'support/toys.dart';

/// A walk round the shop front: it opens, the carousel is swiped, the shelf is dragged, a chip
/// filters, a card is picked and the filter is cleared.
final _browse = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"frame": "opened"},
  {"drag": {"key": "toy carousel"}, "by": [-260, 0], "ms": 400},
  {"wait": 1000},
  {"frame": "swiped"},
  {"drag": {"key": "shelf"}, "by": [-180, 0], "ms": 400},
  {"wait": 1000},
  {"frame": "shelf dragged"},
  {"tap": {"key": "chip classics"}},
  {"wait": 1100},
  {"frame": "classics"},
  {"drag": {"key": "toy carousel"}, "by": [-260, 0], "ms": 400},
  {"wait": 600},
  {"tap": {"key": "card rings"}},
  {"wait": 1000},
  {"frame": "picked rings"},
  {"tap": {"key": "chip all"}},
  {"wait": 1200},
  {"frame": "all again"}
]}''');

/// Phones to check on, in logical px, with the status bar's and the home bar's room.
const _phones = [
  (name: 'small', size: Size(360, 800), top: 24.0, bottom: 16.0),
  (name: 'phone', size: Size(390, 844), top: 47.0, bottom: 34.0),
  (name: 'large', size: Size(430, 932), top: 59.0, bottom: 34.0),
];

/// Gives the test's view a phone's status bar and home bar.
void _insets(WidgetTester tester, double top, double bottom) {
  final padding = FakeViewPadding(top: top, bottom: bottom);
  tester.view
    ..padding = padding
    ..viewPadding = padding;
  addTearDown(tester.view.reset);
}

void main() {
  group('without the 3D view', () {
    Future<void> noGpu() async => throw StateError('no Flutter GPU in this test');

    for (final phone in _phones) {
      testWidgets('the shop front draws nothing out of place, ${phone.name}', (
        tester,
      ) async {
        _insets(tester, phone.top, phone.bottom);
        final report = await checkScene(
          tester,
          () => ShopApp(initialize: noGpu),
          _browse,
          size: phone.size,
          sheet: 'build/sheets/shop-${phone.name}.png',
        );
        expect(report.clean, isTrue, reason: '$report');
        expect(report.moved, greaterThan(8));
      });
    }

    testWidgets('with reduced motion everything is in place at once', (tester) async {
      _insets(tester, 47, 34);
      final report = await checkScene(
        tester,
        () => ShopApp(initialize: noGpu, reduced: true),
        SceneScript.parse('{"steps": [{"wait": 100}, {"frame": "still"}]}'),
        size: const Size(390, 844),
      );
      expect(report.clean, isTrue, reason: '$report');
      expect(report.moved, 0);
    });
  });

  // These draw the 3D shelf through Flutter GPU: run with
  // `flutter test --enable-impeller --enable-flutter-gpu`. Without it they skip.
  group('with the 3D view', () {
    Object? noGpu;
    setUpAll(() async {
      try {
        await Scene.initializeStaticResources();
      } catch (error) {
        noGpu = error;
      }
    });

    // A test's fake time never lets the GPU report a frame done; with pacing off it draws every frame.
    Scene unpaced() => Scene()..maxGpuFramesInFlight = 0;

    for (final phone in _phones.take(2)) {
      testWidgets('the shop front with its shelf, ${phone.name}', (tester) async {
        if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
        _insets(tester, phone.top, phone.bottom);
        // Importing a model waits on real work, which a test's fake time never finishes.
        final models = (await tester.runAsync(
          () => loadShopModels(bundle: DiskBundle()),
        ))!;
        final report = await checkScene(
          tester,
          () => ShopApp(
            initialize: () async {},
            newScene: unpaced,
            models: () => SynchronousFuture(models),
          ),
          _browse,
          size: phone.size,
          sheet: 'build/sheets/shop-${phone.name}-3d.png',
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.clean, isTrue, reason: '$report');
      });
    }
  });
}
