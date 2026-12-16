import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameClock;
import 'package:gerak_flutter/testing.dart';
import 'package:shop/app.dart';
import 'package:provider/provider.dart';
import 'package:shop/src/models/shop_models.dart';
import 'package:shop/src/motion/melt.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/state/shop_controller.dart';
import 'package:shop/src/ui/shop_page.dart';

import 'package:vector_math/vector_math.dart' as vm;

import 'support/toys.dart';

/// A walk round the shop front: it opens, the carousel is swiped back past its first card (it has
/// no ends), the shelf is dragged, the middle card plays its toy, a chip filters, another toy plays
/// and the filter is cleared. A card's key is its toy and its page, counted from the first.
final _browse = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"frame": "opened"},
  {"drag": {"key": "toy carousel"}, "by": [260, 0], "ms": 400},
  {"wait": 1000},
  {"frame": "back past the first"},
  {"drag": {"key": "shelf"}, "by": [-180, 0], "ms": 400},
  {"wait": 1000},
  {"frame": "shelf dragged"},
  {"drag": {"key": "toy carousel"}, "by": [-260, 0], "ms": 400},
  {"wait": 700},
  {"tap": {"key": "card train/1"}},
  {"wait": 1200},
  {"frame": "train plays"},
  {"tap": {"key": "chip classics"}},
  {"wait": 1100},
  {"frame": "classics"},
  {"drag": {"key": "toy carousel"}, "by": [-260, 0], "ms": 400},
  {"wait": 700},
  {"tap": {"key": "card rings/3"}},
  {"wait": 1200},
  {"frame": "rings plays"},
  {"tap": {"key": "chip all"}},
  {"wait": 1200},
  {"frame": "all again"}
]}''');

/// The look changes from night to day and back: each time the old look melts off the screen.
final _melting = SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"frame": "night"},
  {"tap": {"key": "look button"}},
  {"wait": 250},
  {"frame": "night melting"},
  {"wait": 450},
  {"frame": "melting on"},
  {"wait": 1300},
  {"frame": "snowy day"},
  {"tap": {"key": "look button"}},
  {"wait": 700},
  {"frame": "day melting"},
  {"wait": 1300},
  {"frame": "night again"}
]}''');

/// Phones to check on, in logical px, with the status bar's and the home bar's room.
const _phones = [
  (name: 'small', size: Size(360, 800), top: 24.0, bottom: 16.0),
  (name: 'phone', size: Size(390, 844), top: 47.0, bottom: 34.0),
  (name: 'large', size: Size(430, 932), top: 59.0, bottom: 34.0),
];

/// Lets [ms] pass a frame at a time, at 60 frames a second.
Future<void> _frames(WidgetTester tester, double ms) async {
  for (var t = 0.0; t < ms; t += 1000 / 60) {
    await tester.pump(const Duration(microseconds: 16667));
  }
}

/// A clock on the test's fake time, so the motion moves as the test pumps frames. The app's own
/// clock reads a real stopwatch.
FrameClock _testClock(WidgetTester tester) => FrameClock(
  now: () => tester.binding.clock.now().microsecondsSinceEpoch / 1000,
);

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
    Future<void> noGpu() async =>
        throw StateError('no Flutter GPU in this test');

    for (final phone in _phones) {
      testWidgets('the shop front draws nothing out of place, ${phone.name}', (
        tester,
      ) async {
        _insets(tester, phone.top, phone.bottom);
        final report = await checkScene(
          tester,
          () => ShopApp(initialize: noGpu, night: true),
          _browse,
          size: phone.size,
          // The Santa hat is meant to sit on the sign's "T".
          allowOverlap: const {'hat'},
          sheet: 'build/sheets/shop-${phone.name}.png',
        );
        expect(report.clean, isTrue, reason: '$report');
        expect(report.moved, greaterThan(8));
      });
    }

    for (final phone in _phones) {
      testWidgets('the snowy day draws nothing out of place, ${phone.name}', (
        tester,
      ) async {
        _insets(tester, phone.top, phone.bottom);
        final report = await checkScene(
          tester,
          () => ShopApp(initialize: noGpu, night: false),
          _browse,
          size: phone.size,
          allowOverlap: const {'hat'},
          sheet: 'build/sheets/shop-${phone.name}-day.png',
        );
        expect(report.clean, isTrue, reason: '$report');
      });
    }

    testWidgets('the look melts from night to day and back', (tester) async {
      _insets(tester, 47, 34);
      final report = await checkScene(
        tester,
        () => ShopApp(initialize: noGpu, night: true),
        _melting,
        size: const Size(390, 844),
        allowOverlap: const {'hat'},
        sheet: 'build/sheets/shop-melt.png',
      );
      expect(report.clean, isTrue, reason: '$report');
    });

    testWidgets(
      'the sun button melts the night into day; a second tap mid-melt melts back',
      (tester) async {
        _insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        await tester.pumpWidget(
          ShopApp(initialize: noGpu, night: true, clock: _testClock(tester)),
        );
        await _frames(tester, 1800);
        final page = tester.element(find.byType(ShopPage));
        final stage = page.read<ShopStage>();
        final controller = page.read<ShopController>();
        expect(stage.night, isTrue);
        expect(stage.melt.painted, isEmpty, reason: 'opening melts nothing');
        expect(find.bySemanticsLabel('Switch to day'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('look button')));
        await _frames(tester, 100);
        expect(controller.state.night, isFalse);
        expect(stage.night, isFalse);
        expect(find.bySemanticsLabel('Switch to night'), findsOneWidget);
        final first = stage.melt.painted.single;
        expect(first.size, const Size(390, 844));
        expect(first.covered, isFalse);

        // Tapped again as it melts: a new picture, with the first melt in it, melts back.
        await _frames(tester, 500);
        await tester.tap(find.byKey(const ValueKey('look button')));
        await _frames(tester, 100);
        expect(stage.night, isTrue);
        expect(stage.melt.painted, hasLength(2));
        expect(
          first.covered,
          isTrue,
          reason: 'the new picture already shows it',
        );

        await _frames(tester, meltMs + 100);
        expect(stage.melt.painted, isEmpty, reason: 'both have melted away');
        expect(first.picture.debugDisposed, isTrue);
      },
    );

    testWidgets("the shop opens in the phone's look and follows it, melting", (
      tester,
    ) async {
      _insets(tester, 47, 34);
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(
        ShopApp(initialize: noGpu, clock: _testClock(tester)),
      );
      await _frames(tester, 1800);
      final stage = tester.element(find.byType(ShopPage)).read<ShopStage>();
      expect(stage.night, isTrue, reason: 'the phone is dark');
      expect(stage.melt.painted, isEmpty);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await _frames(tester, 100);
      expect(stage.night, isFalse, reason: 'the phone turned light');
      expect(stage.melt.painted, hasLength(1));
      await _frames(tester, meltMs);
      expect(stage.melt.painted, isEmpty);
    });

    testWidgets('with reduced motion the old look only fades', (tester) async {
      _insets(tester, 47, 34);
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      await tester.pumpWidget(
        ShopApp(
          initialize: noGpu,
          night: true,
          reduced: true,
          clock: _testClock(tester),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final stage = tester.element(find.byType(ShopPage)).read<ShopStage>();
      await tester.tap(find.byKey(const ValueKey('look button')));
      await _frames(tester, 100);
      expect(stage.night, isFalse);
      expect(stage.melt.painted, hasLength(1));
      await _frames(tester, meltCalmMs);
      expect(stage.melt.painted, isEmpty, reason: 'a quick fade, not a melt');
    });

    testWidgets(
      'a card either side slides to the middle; only the middle one plays',
      (tester) async {
        _insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        await tester.pumpWidget(ShopApp(initialize: noGpu));
        await tester.pump(const Duration(milliseconds: 1800));
        ShopController controller() =>
            tester.element(find.byType(ShopPage)).read<ShopController>();

        // The train's card peeks in at the right edge; tap what shows of it.
        final peek = tester.getRect(find.byKey(const ValueKey('card train/1')));
        await tester.tapAt(Offset(390 - 8, peek.center.dy));
        // The slide starts on the next frame.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 900));
        expect(
          controller().state.picked,
          isNull,
          reason: 'a side card does not play',
        );
        final middle = tester.getRect(
          find.byKey(const ValueKey('card train/1')),
        );
        expect(
          middle.center.dx,
          closeTo(195, 2),
          reason: 'it slid to the middle',
        );

        await tester.tap(find.byKey(const ValueKey('card train/1')));
        await tester.pump(const Duration(milliseconds: 600));
        expect(
          controller().state.picked,
          'train',
          reason: 'the middle card plays',
        );
      },
    );

    testWidgets('with reduced motion everything is in place at once', (
      tester,
    ) async {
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
      testWidgets('the shop front with its shelf, ${phone.name}', (
        tester,
      ) async {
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
            night: true,
          ),
          _browse,
          size: phone.size,
          // The Santa hat is meant to sit on the sign's "T".
          allowOverlap: const {'hat'},
          sheet: 'build/sheets/shop-${phone.name}-3d.png',
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.clean, isTrue, reason: '$report');
        expect(
          find.textContaining('could not start'),
          findsNothing,
          reason: 'the 3D shelf and its motion load',
        );
      });
    }

    for (final (name, night, script) in [
      ('the snowy day with its shelf', false, _browse),
      ('the look melts over the shelf', true, _melting),
    ]) {
      testWidgets('$name, phone', (tester) async {
        if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
        _insets(tester, 47, 34);
        final models = (await tester.runAsync(
          () => loadShopModels(bundle: DiskBundle()),
        ))!;
        final report = await checkScene(
          tester,
          () => ShopApp(
            initialize: () async {},
            newScene: unpaced,
            models: () => SynchronousFuture(models),
            night: night,
          ),
          script,
          size: const Size(390, 844),
          allowOverlap: const {'hat'},
          sheet:
              'build/sheets/shop-phone-${identical(script, _melting) ? 'melt' : 'day'}-3d.png',
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.clean, isTrue, reason: '$report');
      });
    }

    testWidgets(
      'a tap on the tree shakes it; one on the snow by the digger digs there',
      (tester) async {
        if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
        _insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        final models = (await tester.runAsync(
          () => loadShopModels(bundle: DiskBundle()),
        ))!;
        await tester.pumpWidget(
          ShopApp(
            initialize: () async {},
            newScene: unpaced,
            models: () => SynchronousFuture(models),
          ),
        );
        // Long enough for the toys to land on the shelf and settle, a frame at a time: the engine
        // moves a long gap between frames in short steps.
        await _frames(tester, 3500);
        final page = tester.element(find.byType(ShopPage));
        final stage = page.read<ShopStage>();
        final controller = page.read<ShopController>();
        expect(stage.loadError, isNull);
        expect(stage.centreToy, 'digger');

        // The tree's upper branches, above the digger at the front.
        final tree = stage.scenePoint(vm.Vector3(0, 1.75, 0))!;
        expect(stage.treeAt(tree), isTrue, reason: 'the tree is under $tree');
        expect(
          stage.toyAt(tree),
          isNull,
          reason: 'no toy is under the tree tap',
        );
        expect(stage.snowAt(tree), isNull);

        // The floor in front of the digger, off its tracks: 0.62 from its slew axis, ahead of it.
        final snow = stage.partPoint(
          'digger',
          'tracks',
          vm.Vector3(0.05, 0, 0.62),
        )!;
        final dig = stage.snowAt(snow);
        expect(dig, isNotNull, reason: 'the snow is under $snow');
        expect(dig!.distance, closeTo(0.62, 0.03));
        expect(
          dig.angle,
          closeTo(-85.4, 3),
          reason: 'ahead of the digger is towards its front',
        );

        // On the digger itself it plays, not digs.
        final body = stage.partPoint('digger', 'body', vm.Vector3(0, 0.15, 0))!;
        expect(stage.snowAt(body), isNull);
        expect(stage.toyAt(body), 'digger');

        await tester.tapAt(tree);
        await _frames(tester, 160);
        await _frames(tester, 440);
        await tester.tapAt(snow);
        await _frames(tester, 1350);
        await _frames(tester, 500);
        await _frames(tester, 950);
        await _frames(tester, 1200);
        expect(
          controller.state.picked,
          isNull,
          reason: 'neither tap picks a toy',
        );
        await tester.tapAt(body);
        await _frames(tester, 100);
        expect(controller.state.picked, 'digger');
        await _frames(tester, 3700);
        // The train, which puffs smoke as it goes.
        stage.bringToCentre('train');
        await _frames(tester, 900);
        controller.pick('train');
        await _frames(tester, 1500);
        await _frames(tester, 1500);
      },
    );
  });
}
