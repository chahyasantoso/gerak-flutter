import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

const Size _viewport = Size(400, 800);

Widget _testApp({
  required GlobalKey<NavigatorState> navKey,
  required Widget home,
  bool disableAnimations = false,
  GerakStage? stage,
}) {
  Widget app = WidgetsApp(
    navigatorKey: navKey,
    color: const Color(0xFFFFFFFF),
    pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
        GerakPageRoute<T>(settings: settings, builder: builder),
    home: home,
  );
  if (stage != null) {
    app = GerakStageScope(stage: stage, child: app);
  }
  return MediaQuery(
    data: MediaQueryData(size: _viewport, disableAnimations: disableAnimations),
    child: app,
  );
}

class _SwipedRoute extends GerakPageRoute<void> with HandSwipe<void> {
  _SwipedRoute({super.builder, super.motion});
}

void main() {
  testWidgets('with animations removed a page appears at once, unless its '
      'controller keeps its length', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    Future<int> lengthOf(GerakPageRoute<void> route) async {
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _testApp(navKey: navKey, home: const Text('home')),
      );
      navKey.currentState!.push(route);
      await tester.pump();
      var ms = 0;
      while (!route.animation!.isCompleted && ms < 2000) {
        await tester.pump(const Duration(milliseconds: 1));
        ms += 1;
      }
      await tester.pumpWidget(const SizedBox());
      return ms;
    }

    RouteMotion fade() =>
        RouteMotion.fadeThrough(duration: const Duration(milliseconds: 300));
    final plain = GerakPageRoute<void>(
      motion: fade(),
      builder: (_) => const Text('page'),
    );
    expect(await lengthOf(plain), closeTo(15, 1));
    expect(await lengthOf(_KeptRoute(motion: fade())), closeTo(300, 1));
  });

  group('RouteMotionFrame', () {
    test('clamps scrimOpacity to [0, 1] and borderRadius to >= 0', () {
      const low = RouteMotionFrame(
        pose: <String, double>{'opacity': 1.0},
        scrimOpacity: -0.5,
        borderRadius: -10.0,
      );
      expect(low.scrimOpacity, 0.0);
      expect(low.borderRadius, 0.0);
      expect(low.scrimColor, const Color(0xFF000000));
      expect(low.shadows, isEmpty);

      const high = RouteMotionFrame(
        pose: <String, double>{'opacity': 1.0},
        scrimOpacity: 2.5,
        borderRadius: 16.0,
      );
      expect(high.scrimOpacity, 1.0);
      expect(high.borderRadius, 16.0);

      const nanFrame = RouteMotionFrame(
        pose: <String, double>{'opacity': 1.0},
        scrimOpacity: double.nan,
      );
      expect(nanFrame.scrimOpacity, 0.0);
    });
  });

  group('RouteMotion presets', () {
    test('default durations derive from GerakMotion.standardDefaults', () {
      final slowMs = GerakMotion.standardDefaults.spatial.slow.settlesIn
          .round();
      final normalMs = GerakMotion.standardDefaults.spatial.normal.settlesIn
          .round();
      final effectsMs = GerakMotion.standardDefaults.effects.slow.settlesIn
          .round();

      final shared = RouteMotion.sharedAxis(Axis.horizontal);
      expect(shared.duration, Duration(milliseconds: slowMs));
      expect(shared.reverseDuration, Duration(milliseconds: normalMs));

      final fadeThrough = RouteMotion.fadeThrough();
      expect(fadeThrough.duration, Duration(milliseconds: normalMs));
      expect(fadeThrough.reverseDuration, Duration(milliseconds: effectsMs));

      final cupertino = RouteMotion.cupertino();
      expect(cupertino.duration, Duration(milliseconds: slowMs));
      expect(cupertino.reverseDuration, Duration(milliseconds: slowMs));

      final predictive = RouteMotion.predictiveBack();
      expect(predictive.duration, Duration(milliseconds: slowMs));
      expect(predictive.reverseDuration, Duration(milliseconds: normalMs));

      final customOverride = RouteMotion.sharedAxis(
        Axis.vertical,
        duration: const Duration(milliseconds: 420),
        reverseDuration: const Duration(milliseconds: 180),
      );
      expect(customOverride.duration, const Duration(milliseconds: 420));
      expect(customOverride.reverseDuration, const Duration(milliseconds: 180));
    });

    test('supports exhaustive switch over sealed subclasses', () {
      final presets = <RouteMotion>[
        RouteMotion.sharedAxis(Axis.horizontal),
        RouteMotion.sharedAxis(Axis.vertical),
        RouteMotion.sharedAxisScaled(),
        RouteMotion.fadeThrough(),
        RouteMotion.cupertino(),
        RouteMotion.predictiveBack(),
        RouteMotion.custom(
          ({
            required double open,
            required double secondary,
            required Size viewportSize,
            required bool calm,
          }) => const RouteMotionFrame(pose: <String, double>{}),
        ),
      ];

      final labels = presets
          .map(
            (motion) => switch (motion) {
              SharedAxisRouteMotion(:final kind) => switch (kind) {
                SharedAxisKind.horizontal => 'shared-x',
                SharedAxisKind.vertical => 'shared-y',
                SharedAxisKind.scaled => 'shared-z',
              },
              FadeThroughRouteMotion() => 'fade-through',
              CupertinoRouteMotion() => 'cupertino',
              PredictiveBackRouteMotion() => 'predictive-back',
              CustomRouteMotion() => 'custom',
            },
          )
          .toList();

      expect(labels, <String>[
        'shared-x',
        'shared-y',
        'shared-z',
        'fade-through',
        'cupertino',
        'predictive-back',
        'custom',
      ]);
    });

    test('sharedAxis horizontal slides X and fades over M3 intervals', () {
      final motion = RouteMotion.sharedAxis(Axis.horizontal, travel: 30.0);

      final open0 = motion.evaluate(
        open: 0.0,
        secondary: 0.0,
        viewportSize: _viewport,
      );
      expect(open0.pose['x'], closeTo(30.0, 1e-6));
      expect(open0.pose['y'], 0.0);
      expect(open0.pose['scale'], 1.0);
      expect(open0.pose['opacity'], 0.0);

      final open02 = motion.evaluate(
        open: 0.2,
        secondary: 0.0,
        viewportSize: _viewport,
      );
      expect(open02.pose['x'], greaterThan(0.0));
      expect(open02.pose['x'], lessThan(30.0));
      expect(open02.pose['opacity'], 0.0);

      final open05 = motion.evaluate(
        open: 0.5,
        secondary: 0.0,
        viewportSize: _viewport,
      );
      expect(open05.pose['x'], greaterThan(0.0));
      expect(open05.pose['x'], lessThan(30.0));
      expect(open05.pose['opacity'], greaterThan(0.0));
      expect(open05.pose['opacity'], lessThan(1.0));

      final open1 = motion.evaluate(
        open: 1.0,
        secondary: 0.0,
        viewportSize: _viewport,
      );
      expect(open1.pose['x'], closeTo(0.0, 1e-6));
      expect(open1.pose['opacity'], closeTo(1.0, 1e-6));

      final sec02 = motion.evaluate(
        open: 1.0,
        secondary: 0.2,
        viewportSize: _viewport,
      );
      expect(sec02.pose['x'], lessThan(0.0));
      expect(sec02.pose['opacity'], greaterThan(0.0));
      expect(sec02.pose['opacity'], lessThan(1.0));

      final sec05 = motion.evaluate(
        open: 1.0,
        secondary: 0.5,
        viewportSize: _viewport,
      );
      expect(sec05.pose['x'], lessThan(0.0));
      expect(sec05.pose['opacity'], 0.0);

      final sec1 = motion.evaluate(
        open: 1.0,
        secondary: 1.0,
        viewportSize: _viewport,
      );
      expect(sec1.pose['x'], closeTo(-30.0, 1e-6));
      expect(sec1.pose['opacity'], 0.0);
    });

    test('sharedAxis vertical slides Y and keeps X at 0', () {
      final motion = RouteMotion.sharedAxis(Axis.vertical, travel: 40.0);

      final open0 = motion.evaluate(
        open: 0.0,
        secondary: 0.0,
        viewportSize: _viewport,
      );
      expect(open0.pose['x'], 0.0);
      expect(open0.pose['y'], closeTo(40.0, 1e-6));
      expect(open0.pose['opacity'], 0.0);

      final open05 = motion.evaluate(
        open: 0.5,
        secondary: 0.0,
        viewportSize: _viewport,
      );
      expect(open05.pose['x'], 0.0);
      expect(open05.pose['y'], greaterThan(0.0));
      expect(open05.pose['y'], lessThan(40.0));
      expect(open05.pose['opacity'], greaterThan(0.0));

      final sec1 = motion.evaluate(
        open: 1.0,
        secondary: 1.0,
        viewportSize: _viewport,
      );
      expect(sec1.pose['x'], 0.0);
      expect(sec1.pose['y'], closeTo(-40.0, 1e-6));
      expect(sec1.pose['opacity'], 0.0);
    });

    test(
      'sharedAxisScaled scales 0.8 -> 1.0 entering and 1.0 -> 1.1 covered',
      () {
        final motion = RouteMotion.sharedAxisScaled();

        final open0 = motion.evaluate(
          open: 0.0,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open0.pose['scale'], closeTo(0.8, 1e-6));
        expect(open0.pose['opacity'], 0.0);

        final open05 = motion.evaluate(
          open: 0.5,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open05.pose['scale'], greaterThan(0.8));
        expect(open05.pose['scale'], lessThan(1.0));
        expect(open05.pose['opacity'], greaterThan(0.0));

        final open1 = motion.evaluate(
          open: 1.0,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open1.pose['scale'], closeTo(1.0, 1e-6));
        expect(open1.pose['opacity'], closeTo(1.0, 1e-6));

        final sec02 = motion.evaluate(
          open: 1.0,
          secondary: 0.2,
          viewportSize: _viewport,
        );
        expect(sec02.pose['scale'], greaterThan(1.0));
        expect(sec02.pose['opacity'], greaterThan(0.0));
        expect(sec02.pose['opacity'], lessThan(1.0));

        final sec1 = motion.evaluate(
          open: 1.0,
          secondary: 1.0,
          viewportSize: _viewport,
        );
        expect(sec1.pose['scale'], closeTo(1.1, 1e-6));
        expect(sec1.pose['opacity'], 0.0);
      },
    );

    test(
      'fadeThrough stays invisible below 0.35 and scales from scaleFrom',
      () {
        final motion = RouteMotion.fadeThrough(scaleFrom: 0.92);

        final open0 = motion.evaluate(
          open: 0.0,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open0.pose['opacity'], 0.0);
        expect(open0.pose['scale'], closeTo(0.92, 1e-6));

        final open02 = motion.evaluate(
          open: 0.2,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open02.pose['opacity'], 0.0);
        expect(open02.pose['scale'], closeTo(0.92, 1e-6));

        final open05 = motion.evaluate(
          open: 0.5,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open05.pose['opacity'], greaterThan(0.0));
        expect(open05.pose['opacity'], lessThan(1.0));
        expect(open05.pose['scale'], greaterThan(0.92));
        expect(open05.pose['scale'], lessThan(1.0));

        final open1 = motion.evaluate(
          open: 1.0,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open1.pose['opacity'], closeTo(1.0, 1e-6));
        expect(open1.pose['scale'], closeTo(1.0, 1e-6));

        final sec02 = motion.evaluate(
          open: 1.0,
          secondary: 0.2,
          viewportSize: _viewport,
        );
        expect(sec02.pose['opacity'], greaterThan(0.0));
        expect(sec02.pose['opacity'], lessThan(1.0));

        final sec05 = motion.evaluate(
          open: 1.0,
          secondary: 0.5,
          viewportSize: _viewport,
        );
        expect(sec05.pose['opacity'], 0.0);

        final sec1 = motion.evaluate(
          open: 1.0,
          secondary: 1.0,
          viewportSize: _viewport,
        );
        expect(sec1.pose['opacity'], 0.0);
      },
    );

    test('fadeThrough keeps the page at its size by default', () {
      final motion = RouteMotion.fadeThrough();
      for (final open in [0.0, 0.4, 0.7, 1.0]) {
        final frame = motion.evaluate(
          open: open,
          secondary: 0,
          viewportSize: _viewport,
        );
        expect(frame.pose['scale'], 1);
      }
    });

    test('presets that scale the page do it with a picture, unless live', () {
      expect(RouteMotion.sharedAxisScaled().picture, isTrue);
      expect(RouteMotion.sharedAxisScaled(live: true).picture, isFalse);
      expect(RouteMotion.predictiveBack().picture, isTrue);
      expect(RouteMotion.predictiveBack(live: true).picture, isFalse);
      expect(RouteMotion.fadeThrough().picture, isFalse);
      expect(RouteMotion.fadeThrough(scaleFrom: 0.92).picture, isTrue);
      expect(
        RouteMotion.fadeThrough(scaleFrom: 0.92, live: true).picture,
        isFalse,
      );
      expect(RouteMotion.sharedAxis(Axis.vertical).picture, isFalse);
      expect(RouteMotion.cupertino().picture, isFalse);
    });

    test('a veil fades one page at a time, and never the page itself', () {
      const colour = Color(0xFF102030);
      for (final motion in [
        RouteMotion.sharedAxis(Axis.horizontal, veil: colour),
        RouteMotion.sharedAxisScaled(veil: colour),
        RouteMotion.fadeThrough(veil: colour),
      ]) {
        for (final calm in [false, true]) {
          RouteMotionFrame at(double open, double secondary) => motion.evaluate(
            open: open,
            secondary: secondary,
            viewportSize: _viewport,
            calm: calm,
          );
          for (var i = 0; i <= 20; i += 1) {
            final t = i / 20;
            final coming = at(t, 0), going = at(1, t);
            expect(coming.pose['opacity'], anyOf(0, 1));
            expect(going.pose['opacity'], anyOf(0, 1));
            // Where neither page shows, the colour does, whole.
            final whole = [
              coming.pose['opacity'] == 1 && coming.veilOpacity < 1,
              going.pose['opacity'] == 1 && going.veilOpacity < 1,
            ];
            expect(whole.where((seen) => seen).length, lessThan(2));
            if (t >= 0.35 && t < 1) expect(coming.behindOpacity, 1);
            if (calm) {
              expect((coming.pose['x'], coming.pose['scale']), (0, 1));
            }
          }
          final rest = at(1, 0);
          expect(rest.pose['opacity'], 1);
          expect((rest.veilOpacity, rest.behindOpacity), (0, 0));
          expect(at(0, 0).behindOpacity, 0);
          expect(at(1, 1).pose['opacity'], 0);
          expect(rest.veilColor, colour);
        }
      }
    });

    test('cupertino slides across width with shadow and parallax scrim', () {
      const scrimColor = Color(0xFF112233);
      final motion = RouteMotion.cupertino(
        scrimColor: scrimColor,
        maxScrimOpacity: 0.12,
      );

      final open0 = motion.evaluate(
        open: 0.0,
        secondary: 0.0,
        viewportSize: _viewport,
      );
      expect(open0.pose['x'], closeTo(400.0, 1e-6));
      expect(open0.shadows, isEmpty);
      expect(open0.scrimOpacity, 0.0);

      final open05 = motion.evaluate(
        open: 0.5,
        secondary: 0.0,
        viewportSize: _viewport,
      );
      expect(open05.pose['x'], greaterThan(0.0));
      expect(open05.pose['x'], lessThan(400.0));
      expect(open05.shadows, isNotEmpty);
      expect(open05.scrimOpacity, 0.0);

      final open1 = motion.evaluate(
        open: 1.0,
        secondary: 0.0,
        viewportSize: _viewport,
      );
      expect(open1.pose['x'], closeTo(0.0, 1e-6));
      expect(open1.shadows, isEmpty);
      expect(open1.scrimOpacity, 0.0);

      final sec05 = motion.evaluate(
        open: 1.0,
        secondary: 0.5,
        viewportSize: _viewport,
      );
      expect(sec05.pose['x'], lessThan(0.0));
      expect(sec05.scrimOpacity, closeTo(0.06, 1e-6));
      expect(sec05.scrimColor, scrimColor);

      final sec1 = motion.evaluate(
        open: 1.0,
        secondary: 1.0,
        viewportSize: _viewport,
      );
      expect(sec1.pose['x'], closeTo(-400.0 / 3.0, 1e-6));
      expect(sec1.scrimOpacity, closeTo(0.12, 1e-6));
    });

    test(
      'predictiveBack scales, rounds corners, fades in tail, and scrims',
      () {
        final motion = RouteMotion.predictiveBack(
          minScale: 0.9,
          radius: 24.0,
          maxScrimOpacity: 0.16,
        );

        final open1 = motion.evaluate(
          open: 1.0,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open1.pose['scale'], closeTo(1.0, 1e-6));
        expect(open1.pose['x'], closeTo(0.0, 1e-6));
        expect(open1.pose['opacity'], closeTo(1.0, 1e-6));
        expect(open1.borderRadius, closeTo(0.0, 1e-6));
        expect(open1.scrimOpacity, closeTo(0.0, 1e-6));

        final open05 = motion.evaluate(
          open: 0.5,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open05.pose['scale'], greaterThan(0.9));
        expect(open05.pose['scale'], lessThan(1.0));
        expect(open05.pose['x'], greaterThan(0.0));
        expect(open05.pose['opacity'], closeTo(1.0, 1e-6));
        expect(open05.borderRadius, greaterThan(0.0));
        expect(open05.borderRadius, lessThan(24.0));
        expect(open05.scrimOpacity, greaterThan(0.0));

        final open02 = motion.evaluate(
          open: 0.2,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open02.pose['opacity'], greaterThan(0.0));
        expect(open02.pose['opacity'], lessThan(1.0));
        expect(open02.borderRadius, greaterThan(0.0));
        expect(open02.scrimOpacity, greaterThan(0.0));

        final open0 = motion.evaluate(
          open: 0.0,
          secondary: 0.0,
          viewportSize: _viewport,
        );
        expect(open0.pose['scale'], closeTo(0.9, 1e-6));
        expect(open0.borderRadius, closeTo(24.0, 1e-6));
        expect(open0.pose['opacity'], closeTo(0.0, 1e-6));
        expect(open0.scrimOpacity, closeTo(0.0, 1e-6));
      },
    );

    test('custom delegates evaluation and preserves custom durations', () {
      var receivedCalm = false;
      final motion = RouteMotion.custom(
        ({
          required double open,
          required double secondary,
          required Size viewportSize,
          required bool calm,
        }) {
          receivedCalm = calm;
          return RouteMotionFrame(
            pose: <String, double>{
              'x': viewportSize.width * (1.0 - open),
              'opacity': open * (1.0 - secondary),
            },
            scrimOpacity: secondary * 0.5,
          );
        },
        duration: const Duration(milliseconds: 250),
        reverseDuration: const Duration(milliseconds: 150),
      );

      expect(motion.duration, const Duration(milliseconds: 250));
      expect(motion.reverseDuration, const Duration(milliseconds: 150));

      final frame = motion.evaluate(
        open: 0.5,
        secondary: 0.2,
        viewportSize: _viewport,
        calm: true,
      );
      expect(receivedCalm, isTrue);
      expect(frame.pose['x'], closeTo(200.0, 1e-6));
      expect(frame.pose['opacity'], closeTo(0.4, 1e-6));
      expect(frame.scrimOpacity, closeTo(0.1, 1e-6));
    });

    test(
      'calm: true enforces fade-only invariant across all built-in presets',
      () {
        final presets = <RouteMotion>[
          RouteMotion.sharedAxis(Axis.horizontal),
          RouteMotion.sharedAxis(Axis.vertical),
          RouteMotion.sharedAxisScaled(),
          RouteMotion.fadeThrough(),
          RouteMotion.cupertino(),
          RouteMotion.predictiveBack(),
        ];

        const samples = <double>[0.0, 0.2, 0.5, 1.0];

        for (final motion in presets) {
          for (final open in samples) {
            for (final secondary in samples) {
              final frame = motion.evaluate(
                open: open,
                secondary: secondary,
                viewportSize: _viewport,
                calm: true,
              );
              expect(
                frame.pose['x'],
                0.0,
                reason: '$motion open=$open sec=$secondary',
              );
              expect(
                frame.pose['y'],
                0.0,
                reason: '$motion open=$open sec=$secondary',
              );
              expect(
                frame.pose['scale'],
                1.0,
                reason: '$motion open=$open sec=$secondary',
              );
              expect(
                frame.pose['opacity'],
                closeTo(open * (1.0 - secondary), 1e-6),
                reason: '$motion open=$open sec=$secondary',
              );
              expect(frame.borderRadius, 0.0);
              expect(frame.shadows, isEmpty);
              expect(frame.scrimOpacity, 0.0);
            }
          }
        }
      },
    );
  });

  group('GerakPageRoute with RouteMotion', () {
    testWidgets(
      'pushes and pops with sharedAxis motion and uses motion durations',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final motion = RouteMotion.sharedAxis(
          Axis.horizontal,
          duration: const Duration(milliseconds: 200),
          reverseDuration: const Duration(milliseconds: 100),
        );

        await tester.pumpWidget(
          _testApp(navKey: navKey, home: const Text('home')),
        );

        final route = GerakPageRoute<void>(
          motion: motion,
          builder: (_) => const Text('detail'),
        );
        expect(route.transitionDuration, const Duration(milliseconds: 200));
        expect(
          route.reverseTransitionDuration,
          const Duration(milliseconds: 100),
        );

        navKey.currentState!.push<void>(route);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('detail'), findsOneWidget);
        final transformFinder = find.ancestor(
          of: find.text('detail'),
          matching: find.byType(Transform),
        );
        expect(transformFinder, findsOneWidget);

        await tester.pumpAndSettle();
        expect(find.text('detail'), findsOneWidget);
        // At rest (open=1, secondary=0), wrapper tree stays invariant with neutral opacity=1.
        final settledOpacity = tester.widget<Opacity>(
          find.ancestor(
            of: find.text('detail'),
            matching: find.byType(Opacity),
          ),
        );
        expect(settledOpacity.opacity, equals(1.0));

        navKey.currentState!.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('detail'), findsOneWidget);

        await tester.pumpAndSettle();
        expect(find.text('detail'), findsNothing);
        expect(find.text('home'), findsOneWidget);
      },
    );

    testWidgets('pushes and pops with fadeThrough motion', (tester) async {
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _testApp(navKey: navKey, home: const Text('home')),
      );

      navKey.currentState!.push<void>(
        GerakPageRoute<void>(
          motion: RouteMotion.fadeThrough(
            duration: const Duration(milliseconds: 200),
          ),
          builder: (_) => const Text('fade-detail'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      for (var i = 0; i < 6; i += 1) {
        await tester.pump(const Duration(milliseconds: 20));
      }

      final opacityWidget = tester.widget<Opacity>(
        find.ancestor(
          of: find.text('fade-detail'),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacityWidget.opacity, greaterThan(0.0));
      expect(opacityWidget.opacity, lessThan(1.0));

      await tester.pumpAndSettle();
      expect(find.text('fade-detail'), findsOneWidget);

      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('fade-detail'), findsNothing);
    });

    testWidgets('a page that shows later is drawn as the transition sets off', (
      tester,
    ) async {
      for (final veil in [null, const Color(0xFFFFFFFF)]) {
        final navKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          _testApp(navKey: navKey, home: const Text('home')),
        );
        var paints = 0;
        navKey.currentState!.push<void>(
          GerakPageRoute<void>(
            motion: RouteMotion.fadeThrough(
              duration: const Duration(milliseconds: 400),
              veil: veil,
            ),
            builder: (_) => CustomPaint(
              key: const ValueKey('page'),
              painter: _CountingPainter(() => paints += 1),
              child: const SizedBox.expand(),
            ),
          ),
        );
        double opacity() => tester
            .widget<Opacity>(
              find.ancestor(
                of: find.byKey(const ValueKey('page')),
                matching: find.byType(Opacity),
              ),
            )
            .opacity;

        await tester.pump();
        expect((opacity(), paints), (0, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(opacity(), 0.004);
        expect(paints, 1);
        await tester.pump(const Duration(milliseconds: 16));
        expect(opacity(), 0);
        await tester.pumpAndSettle();
        expect(opacity(), 1);
        expect(paints, 1, reason: 'its first drawing came early');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a scaled page moves as one picture, and is live again after', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _testApp(navKey: navKey, home: const Text('home')),
      );
      for (final live in [false, true]) {
        final ticks = ValueNotifier(0);
        addTearDown(ticks.dispose);
        var paints = 0;
        navKey.currentState!.push<void>(
          GerakPageRoute<void>(
            motion: RouteMotion.sharedAxisScaled(
              duration: const Duration(milliseconds: 400),
              live: live,
            ),
            builder: (_) => CustomPaint(
              painter: _CountingPainter(() => paints += 1, repaint: ticks),
              child: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pump();
        for (var i = 0; i < 20; i += 1) {
          ticks.value += 1;
          await tester.pump(const Duration(milliseconds: 16));
        }
        // Moving inside the page only shows on a live page.
        expect(paints, live ? greaterThan(5) : 1);
        await tester.pumpAndSettle();
        final before = paints;
        ticks.value += 1;
        await tester.pump();
        expect(paints, before + 1);
        navKey.currentState!.pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a veiled page is covered by the colour, not faded', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      final shot = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: shot,
          child: _testApp(
            navKey: navKey,
            home: const ColoredBox(
              color: Color(0xFFFF0000),
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      Future<Color> middle() async {
        final boundary =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = boundary.toImageSync();
        final bytes = (await tester.runAsync(image.toByteData))!;
        final at = (image.height ~/ 2 * image.width + image.width ~/ 2) * 4;
        image.dispose();
        return Color.fromARGB(
          255,
          bytes.getUint8(at),
          bytes.getUint8(at + 1),
          bytes.getUint8(at + 2),
        );
      }

      navKey.currentState!.push<void>(
        GerakPageRoute<void>(
          motion: RouteMotion.fadeThrough(
            duration: const Duration(milliseconds: 1000),
            veil: const Color(0xFF000000),
          ),
          builder: (_) => const ColoredBox(
            color: Color(0xFF00FF00),
            child: SizedBox.expand(),
          ),
        ),
      );
      await tester.pump();
      Future<void> run(int ms) async {
        for (var i = 0; i < ms ~/ 10; i += 1) {
          await tester.pump(const Duration(milliseconds: 10));
        }
      }

      await run(200);
      final early = await middle();
      expect(early.r, inExclusiveRange(0.1, 1));
      expect(early.g, 0, reason: 'only the page that goes');
      await run(160);
      final met = await middle();
      expect(met.r, 0);
      expect(met.g, lessThan(0.2));
      await run(100);
      final late = await middle();
      expect(late.r, 0);
      expect(late.g, inExclusiveRange(0.1, 1));
      await tester.pumpAndSettle();
      expect(await middle(), const Color(0xFF00FF00));
    });

    testWidgets('pushes and pops with cupertino motion (shadow & scrim)', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _testApp(navKey: navKey, home: const Text('home')),
      );

      navKey.currentState!.push<void>(
        GerakPageRoute<void>(
          motion: RouteMotion.cupertino(
            duration: const Duration(milliseconds: 200),
          ),
          builder: (_) => const Text('page-1'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Entering page paints leading shadow via DecoratedBox.
      final midDecorated = tester.widget<DecoratedBox>(
        find.ancestor(
          of: find.text('page-1'),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect((midDecorated.decoration as BoxDecoration).boxShadow, isNotEmpty);

      await tester.pumpAndSettle();
      // Shadow cleared once settled while keeping the DecoratedBox mounted.
      final settledDecorated = tester.widget<DecoratedBox>(
        find.ancestor(
          of: find.text('page-1'),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect((settledDecorated.decoration as BoxDecoration).boxShadow, isEmpty);

      // Push a second route over page-1 so page-1 becomes covered with scrim.
      navKey.currentState!.push<void>(
        GerakPageRoute<void>(
          motion: RouteMotion.cupertino(
            duration: const Duration(milliseconds: 200),
          ),
          builder: (_) => const Text('page-2'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(ColoredBox), findsWidgets);

      await tester.pumpAndSettle();
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets(
      'pushes and pops with predictiveBack motion (ClipRRect & scrim)',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          _testApp(navKey: navKey, home: const Text('home')),
        );

        navKey.currentState!.push<void>(
          GerakPageRoute<void>(
            motion: RouteMotion.predictiveBack(
              duration: const Duration(milliseconds: 200),
            ),
            builder: (_) => const Text('predictive-detail'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final midClip = tester.widget<ClipRRect>(
          find.ancestor(
            of: find.text('predictive-detail'),
            matching: find.byType(ClipRRect),
          ),
        );
        expect(midClip.clipBehavior, Clip.antiAlias);
        expect(midClip.borderRadius, isNot(BorderRadius.zero));
        expect(find.byType(ColoredBox), findsWidgets);

        await tester.pumpAndSettle();
        // At rest, ClipRRect stays mounted with Clip.none and zero radius.
        final settledClip = tester.widget<ClipRRect>(
          find.ancestor(
            of: find.text('predictive-detail'),
            matching: find.byType(ClipRRect),
          ),
        );
        expect(settledClip.clipBehavior, Clip.none);
        expect(settledClip.borderRadius, BorderRadius.zero);

        navKey.currentState!.pop();
        await tester.pumpAndSettle();
        expect(find.text('predictive-detail'), findsNothing);
      },
    );

    testWidgets(
      'reads MotionPolicy.reduced from GerakStageScope automatically',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final stage = GerakStage(
          clock: ManualClock(),
          policy: MotionPolicy.reduced,
        );
        addTearDown(stage.dispose);

        await tester.pumpWidget(
          _testApp(navKey: navKey, stage: stage, home: const Text('home')),
        );

        navKey.currentState!.push<void>(
          GerakPageRoute<void>(
            motion: RouteMotion.predictiveBack(
              duration: const Duration(milliseconds: 200),
            ),
            builder: (_) => const Text('calm-from-stage'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Reduced motion: fade-only, identity Transform, unclipped ClipRRect.
        final opacity = tester.widget<Opacity>(
          find.ancestor(
            of: find.text('calm-from-stage'),
            matching: find.byType(Opacity),
          ),
        );
        expect(opacity.opacity, lessThan(1.0));
        final transform = tester.widget<Transform>(
          find.ancestor(
            of: find.text('calm-from-stage'),
            matching: find.byType(Transform),
          ),
        );
        expect(transform.transform.isIdentity(), isTrue);
        final clip = tester.widget<ClipRRect>(
          find.ancestor(
            of: find.text('calm-from-stage'),
            matching: find.byType(ClipRRect),
          ),
        );
        expect(clip.clipBehavior, Clip.none);
      },
    );

    testWidgets('respects explicit policy override over GerakStageScope', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      final stage = GerakStage(
        clock: ManualClock(),
        policy: MotionPolicy.reduced,
      );
      addTearDown(stage.dispose);

      await tester.pumpWidget(
        _testApp(navKey: navKey, stage: stage, home: const Text('home')),
      );

      navKey.currentState!.push<void>(
        GerakPageRoute<void>(
          motion: RouteMotion.sharedAxis(
            Axis.horizontal,
            duration: const Duration(milliseconds: 200),
          ),
          policy: MotionPolicy.full,
          builder: (_) => const Text('forced-full'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final transform = tester.widget<Transform>(
        find.ancestor(
          of: find.text('forced-full'),
          matching: find.byType(Transform),
        ),
      );
      expect(transform.transform.isIdentity(), isFalse);
    });

    testWidgets(
      'falls back to MediaQuery.disableAnimations when no GerakStageScope exists',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          _testApp(
            navKey: navKey,
            disableAnimations: true,
            home: const Text('home'),
          ),
        );

        navKey.currentState!.push<void>(
          GerakPageRoute<void>(
            motion: RouteMotion.cupertino(
              duration: const Duration(milliseconds: 200),
            ),
            builder: (_) => const Text('calm-from-media-query'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final opacity = tester.widget<Opacity>(
          find.ancestor(
            of: find.text('calm-from-media-query'),
            matching: find.byType(Opacity),
          ),
        );
        expect(opacity.opacity, lessThan(1.0));
        final transform = tester.widget<Transform>(
          find.ancestor(
            of: find.text('calm-from-media-query'),
            matching: find.byType(Transform),
          ),
        );
        expect(transform.transform.isIdentity(), isTrue);
        final decorated = tester.widget<DecoratedBox>(
          find.ancestor(
            of: find.text('calm-from-media-query'),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect(
          (decorated.decoration as BoxDecoration).boxShadow ?? const [],
          isEmpty,
        );
      },
    );

    testWidgets('retains legacy behavior when motion is omitted', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _testApp(navKey: navKey, home: const Text('home')),
      );

      final route = GerakPageRoute<void>(
        builder: (_) => const Text('legacy-page'),
      );
      expect(route.motion, isNull);
      expect(route.transitionDuration, const Duration(milliseconds: 300));
      expect(
        route.reverseTransitionDuration,
        const Duration(milliseconds: 300),
      );

      navKey.currentState!.push<void>(route);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('legacy-page'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('legacy-page'),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      expect(
        find.ancestor(
          of: find.text('legacy-page'),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
    });

    testWidgets(
      'preserves stateful page identity across push, settle, cover, uncover, and pop',
      (tester) async {
        for (final preset in <RouteMotion>[
          RouteMotion.predictiveBack(
            duration: const Duration(milliseconds: 200),
          ),
          RouteMotion.cupertino(duration: const Duration(milliseconds: 200)),
        ]) {
          final navKey = GlobalKey<NavigatorState>();
          final pageKey = GlobalKey<_MountCounterPageState>();
          var mounts = 0;

          await tester.pumpWidget(
            _testApp(navKey: navKey, home: const Text('home')),
          );

          navKey.currentState!.push<void>(
            GerakPageRoute<void>(
              motion: preset,
              builder: (_) =>
                  _MountCounterPage(key: pageKey, onInit: () => mounts += 1),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(mounts, 1);
          final initialState = pageKey.currentState!;
          initialState.increment();
          expect(initialState.count, 1);

          await tester.pumpAndSettle();
          expect(mounts, 1);
          expect(identical(pageKey.currentState, initialState), isTrue);
          expect(initialState.count, 1);

          navKey.currentState!.push<void>(
            GerakPageRoute<void>(
              motion: preset,
              builder: (_) => const Text('covering'),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(mounts, 1);
          expect(identical(pageKey.currentState, initialState), isTrue);

          await tester.pumpAndSettle();
          expect(mounts, 1);
          expect(identical(pageKey.currentState, initialState), isTrue);

          navKey.currentState!.pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          await tester.pumpAndSettle();
          expect(mounts, 1);
          expect(identical(pageKey.currentState, initialState), isTrue);
          expect(initialState.count, 1);

          navKey.currentState!.pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(mounts, 1);
          expect(identical(pageKey.currentState, initialState), isTrue);
          expect(initialState.count, 1);

          await tester.pumpAndSettle();
          expect(mounts, 1);
        }
      },
    );
  });

  testWidgets('a cupertino page stays under the finger on a swipe back', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    const page = ValueKey('swiped page');
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(800, 600)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Navigator(
            key: navigator,
            onGenerateRoute: (_) => GerakPageRoute<void>(
              motion: RouteMotion.cupertino(),
              builder: (_) => const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    final route = _SwipedRoute(
      motion: RouteMotion.cupertino(),
      builder: (_) => const SizedBox.expand(key: page),
    );
    navigator.currentState!.push(route);
    await tester.pumpAndSettle();
    double x() => tester.getTopLeft(find.byKey(page)).dx;

    route.swipeStart();
    for (final share in [0.1, 0.25, 0.5, 0.75]) {
      route.swipeTo(share);
      await tester.pump();
      expect(x(), closeTo(share * 800, 0.01));
    }

    // Letting go carries on from the finger, with no jump.
    route.swipeSettle(close: false);
    await tester.pump();
    expect(x(), closeTo(600, 0.01));
    await tester.pumpAndSettle();
    expect(x(), 0);
  });
}

class _CountingPainter extends CustomPainter {
  final VoidCallback onPaint;

  _CountingPainter(this.onPaint, {super.repaint});

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_CountingPainter old) => false;
}

class _MountCounterPage extends StatefulWidget {
  final VoidCallback onInit;
  const _MountCounterPage({super.key, required this.onInit});

  @override
  State<_MountCounterPage> createState() => _MountCounterPageState();
}

class _MountCounterPageState extends State<_MountCounterPage> {
  int count = 0;

  void increment() => setState(() => count += 1);

  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => Text('mounted-$count');
}

/// The guide's way to a page that really fades with animations removed.
class _KeptRoute extends GerakPageRoute<void> {
  _KeptRoute({required RouteMotion super.motion})
    : super(builder: (_) => const Text('page'));

  @override
  AnimationController createAnimationController() => AnimationController(
    vsync: navigator!,
    duration: transitionDuration,
    reverseDuration: reverseTransitionDuration,
    animationBehavior: AnimationBehavior.preserve,
  );
}
