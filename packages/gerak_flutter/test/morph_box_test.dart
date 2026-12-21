import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/morph_box.dart'
    show isMorphBox, morphBoxBoundsOf;
import 'package:gerak_flutter/testing.dart';

/// Counts `performLayout` calls on its child subtree to verify zero per-frame
/// relayout during [MorphBox] pose animations.
class _LayoutCounter extends SingleChildRenderObjectWidget {
  final VoidCallback onLayout;
  const _LayoutCounter({required this.onLayout, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLayoutCounter(onLayout);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLayoutCounter renderObject,
  ) {
    renderObject.onLayout = onLayout;
  }
}

class _RenderLayoutCounter extends RenderProxyBox {
  VoidCallback onLayout;
  _RenderLayoutCounter(this.onLayout);

  @override
  void performLayout() {
    onLayout();
    super.performLayout();
  }
}

/// Finds the enclosing [RenderOpacity] directly wrapping the widget matched by
/// [finder] (used to read `_RenderMorphFade` live opacity during morph flights).
double _morphFadeOpacityOf(WidgetTester tester, Finder finder) {
  final element = tester.element(finder);
  RenderObject? render = element.renderObject;
  while (render != null) {
    if (render is RenderOpacity) return render.opacity;
    render = render.parent;
  }
  throw StateError('No RenderOpacity ancestor found for $finder');
}

class _MorphSpotPairApp extends StatefulWidget {
  static const _fromRadius = BorderRadius.all(Radius.circular(8));
  static const _toRadius = BorderRadius.only(
    topLeft: Radius.circular(24),
    topRight: Radius.circular(20),
    bottomRight: Radius.circular(12),
    bottomLeft: Radius.circular(4),
  );
  static const _fromSize = Size(80, 60);
  static const _toSize = Size(260, 200);

  final Color? morphColor;
  final bool scrubbed;
  final AnimationController? controller;
  final GlobalKey<RouteFlightState>? flightKey;
  final MotionPolicy policy;

  const _MorphSpotPairApp({
    this.morphColor = const Color(0xFFFFFFFF),
    this.scrubbed = false,
    this.controller,
    this.flightKey,
    this.policy = MotionPolicy.full,
  });

  @override
  State<_MorphSpotPairApp> createState() => _MorphSpotPairAppState();
}

class _MorphSpotPairAppState extends State<_MorphSpotPairApp> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
    policy: widget.policy,
  );

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  Route<void> _pageB() => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, _, _) => Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xFFF0F0F0))),
        Positioned(
          left: 200,
          top: 160,
          child: FlightSpot(
            tag: 'card',
            radius: _MorphSpotPairApp._toRadius,
            child: SizedBox(
              key: const ValueKey('dest-child'),
              width: _MorphSpotPairApp._toSize.width,
              height: _MorphSpotPairApp._toSize.height,
              child: const ColoredBox(color: Color(0xFF2266CC)),
            ),
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          child: GestureDetector(
            key: const ValueKey('back'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              RouteFlight.of(context).fly('card', ms: 320);
              Navigator.of(context).pop();
            },
            child: const SizedBox(width: 80, height: 80),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: RouteFlight(
        key: widget.flightKey,
        engine: engine,
        child: Navigator(
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            pageBuilder: (context, _, _) => Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(color: Color(0xFFFFFFFF)),
                ),
                Positioned(
                  left: 24,
                  top: 24,
                  child: FlightSpot(
                    tag: 'card',
                    radius: _MorphSpotPairApp._fromRadius,
                    child: SizedBox(
                      key: const ValueKey('src-child'),
                      width: _MorphSpotPairApp._fromSize.width,
                      height: _MorphSpotPairApp._fromSize.height,
                      child: const ColoredBox(color: Color(0xFFCC3344)),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: GestureDetector(
                    key: const ValueKey('open'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      RouteFlight.of(context).fly(
                        'card',
                        ms: 360,
                        morph: true,
                        morphColor: widget.morphColor,
                        animation: widget.scrubbed ? widget.controller : null,
                      );
                      Navigator.of(context).push<void>(_pageB());
                    },
                    child: const SizedBox(width: 80, height: 80),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _StandaloneMorphScene extends StatefulWidget {
  final bool jumpSize;
  final bool jumpRadius;
  const _StandaloneMorphScene({this.jumpSize = false, this.jumpRadius = false});

  @override
  State<_StandaloneMorphScene> createState() => _StandaloneMorphSceneState();
}

class _StandaloneMorphSceneState extends State<_StandaloneMorphScene> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  final node = GerakNode(name: 'card');
  late final GerakElement<GerakNode> element;

  @override
  void initState() {
    super.initState();
    element = engine.element(node, const {
      'width': 80,
      'height': 60,
      'radiusTL': 8,
      'radiusTR': 8,
      'radiusBR': 8,
      'radiusBL': 8,
    });
  }

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  void _trigger() {
    if (widget.jumpSize) {
      final jumpy = Move<void>((t, start, _, _) {
        if (t > 320) return null;
        final u = (t / 300).clamp(0.0, 1.0);
        final leap = t >= 150 ? 110.0 : 0.0;
        return {'width': 80 + 40 * u + leap, 'height': 60 + 20 * u + leap / 2};
      }, name: 'jumpSize');
      element.run(jumpy, null);
      return;
    }
    if (widget.jumpRadius) {
      final jumpy = Move<void>((t, start, _, _) {
        if (t > 320) return null;
        final u = (t / 300).clamp(0.0, 1.0);
        final leap = t >= 150 ? 30.0 : 0.0;
        return {
          'radiusTL': 8 + 4 * u + leap,
          'radiusTR': 8 + 4 * u + leap,
          'radiusBR': 8 + 4 * u,
          'radiusBL': 8 + 4 * u,
        };
      }, name: 'jumpRadius');
      element.run(jumpy, null);
      return;
    }
    element.run(
      easeTo,
      const EaseToParams(
        to: {
          'width': 260,
          'height': 180,
          'radiusTL': 28,
          'radiusTR': 20,
          'radiusBR': 12,
          'radiusBL': 4,
        },
        ms: 360,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Center(
            child: MorphBox(
              node: node,
              maxSize: const Size(300, 220),
              color: const Color(0xFF2266CC),
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            child: GestureDetector(
              key: const ValueKey('go'),
              behavior: HitTestBehavior.opaque,
              onTap: _trigger,
              child: const SizedBox(width: 80, height: 80),
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  group('MorphBox standalone', () {
    testWidgets(
      'animates width, height, uniform radius, and per-corner radii with zero rebuilds and zero relayouts',
      (tester) async {
        final clock = ManualClock(0);
        final writer = WidgetWriter();
        final engine = createEngine<GerakNode>(clock: clock, writer: writer);
        addTearDown(engine.dispose);

        final node = GerakNode(name: 'box');
        final el = engine.element(node, const {
          'width': 80,
          'height': 60,
          'radius': 6,
        });

        var buildCount = 0;
        var layoutCount = 0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: MorphBox(
                node: node,
                maxSize: const Size(240, 180),
                alignment: Alignment.center,
                color: const Color(0xFF112233),
                child: _LayoutCounter(
                  onLayout: () => layoutCount += 1,
                  child: Builder(
                    builder: (_) {
                      buildCount += 1;
                      return const ColoredBox(color: Color(0xFF4488CC));
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        expect(buildCount, 1);
        expect(layoutCount, 1);

        final render = tester.renderObject(find.byType(MorphBox));
        expect(isMorphBox(render), isTrue);
        expect(isMorphBox(tester.renderObject(find.byType(Align))), isFalse);

        final initial = morphBoxBoundsOf(render)!;
        expect(initial.rect, const Rect.fromLTWH(80, 60, 80, 60));
        expect(initial.radius, BorderRadius.circular(6));

        // Animate width, height, uniform radius, and per-corner overrides.
        el.run(
          easeTo,
          const EaseToParams(
            to: {
              'width': 200,
              'height': 140,
              'radius': 16,
              'radiusTL': 28,
              'radiusBR': 4,
            },
            ms: 200,
          ),
        );

        for (var t = 16.0; t <= 220.0; t += 16.0) {
          clock.to(t);
          await tester.pump();
        }

        expect(buildCount, 1, reason: 'zero widget rebuilds while morphing');
        expect(layoutCount, 1, reason: 'zero relayouts while morphing');

        final settled = morphBoxBoundsOf(render)!;
        expect(settled.rect.width, closeTo(200, 1e-3));
        expect(settled.rect.height, closeTo(140, 1e-3));
        // Centered inside maxSize (240x180): left = 20, top = 20.
        expect(settled.rect.left, closeTo(20, 1e-3));
        expect(settled.rect.top, closeTo(20, 1e-3));
        expect(settled.radius.topLeft.x, closeTo(28, 1e-3));
        expect(settled.radius.topRight.x, closeTo(16, 1e-3));
        expect(settled.radius.bottomRight.x, closeTo(4, 1e-3));
        expect(settled.radius.bottomLeft.x, closeTo(16, 1e-3));
      },
    );

    testWidgets(
      'maxSize layout contract, natural size fallback, alignment anchoring, and negative clamping',
      (tester) async {
        final node = GerakNode(
          name: 'aligned',
          rest: const {'width': 100, 'height': 50, 'radius': -10},
        );

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: MorphBox(
                node: node,
                maxSize: const Size(200, 120),
                alignment: Alignment.bottomRight,
                fallbackRadius: BorderRadius.circular(12),
                child: const SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        );

        final box = tester.renderObject<RenderBox>(find.byType(MorphBox));
        expect(box.size, const Size(200, 120));
        final bounds = morphBoxBoundsOf(box)!;
        // Anchored bottom-right inside 200x120: left = 100, top = 70.
        expect(bounds.rect, const Rect.fromLTWH(100, 70, 100, 50));
        // Negative radius is clamped to 0.
        expect(bounds.radius, BorderRadius.zero);

        // Without maxSize, adopts child's natural layout size and fallbackRadius.
        final naturalNode = GerakNode(name: 'natural');
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: MorphBox(
                node: naturalNode,
                alignment: Alignment.topLeft,
                fallbackRadius: const BorderRadius.only(
                  topLeft: Radius.circular(10),
                  bottomRight: Radius.circular(18),
                ),
                child: const SizedBox(width: 140, height: 90),
              ),
            ),
          ),
        );

        final naturalBox = tester.renderObject<RenderBox>(
          find.byType(MorphBox),
        );
        expect(naturalBox.size, const Size(140, 90));
        final naturalBounds = morphBoxBoundsOf(naturalBox)!;
        expect(naturalBounds.rect, const Rect.fromLTWH(0, 0, 140, 90));
        expect(naturalBounds.radius.topLeft, const Radius.circular(10));
        expect(naturalBounds.radius.bottomRight, const Radius.circular(18));
      },
    );

    testWidgets(
      'hit-testing accepts taps inside active RRect and rejects taps outside rect or rounded corners',
      (tester) async {
        final node = GerakNode(
          name: 'hit',
          rest: const {'width': 100, 'height': 100, 'radius': 40},
        );
        var taps = 0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: MorphBox(
                node: node,
                maxSize: const Size(200, 200),
                alignment: Alignment.center,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps += 1,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );

        // Active rect is centered in 200x200 => Rect.fromLTWH(50, 50, 100, 100)
        // with corner radius 40.
        // 1. Outside the active rect (in the laid-out 200x200 box, at (20, 20)).
        await tester.tapAt(const Offset(20, 20));
        expect(taps, 0);

        // 2. Inside the active bounding rect (52, 52), but clipped off by radius 40.
        await tester.tapAt(const Offset(52, 52));
        expect(taps, 0);

        // 3. Inside the rounded rect center (100, 100).
        await tester.tapAt(const Offset(100, 100));
        expect(taps, 1);
      },
    );
  });

  group('RouteFlight morph: true and FlightSpot(radius:)', () {
    testWidgets(
      'scrubbed morph flight keeps scaleX/scaleY at 1, layouts both children at own sizes, morphs size/radius, and matches M3 fade-through timings',
      (tester) async {
        final controller = AnimationController(
          vsync: tester,
          duration: const Duration(milliseconds: 400),
        );
        addTearDown(controller.dispose);
        final flightKey = GlobalKey<RouteFlightState>();

        await tester.pumpWidget(
          _MorphSpotPairApp(
            scrubbed: true,
            controller: controller,
            flightKey: flightKey,
          ),
        );
        await tester.pump();

        // Start scrubbed morph flight.
        await tester.tap(find.byKey(const ValueKey('open')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));

        expect(flightKey.currentState!.isFlying('card'), isTrue);
        expect(
          flightKey.currentState!.flightState('card'),
          const ScrubbedFlight(reverse: false, smoothed: false),
        );

        final morphFinder = find.byType(MorphBox);
        expect(morphFinder, findsOneWidget);
        final morphWidget = tester.widget<MorphBox>(morphFinder);
        final flightNode = morphWidget.node;
        final morphRender = tester.renderObject(morphFinder);

        // Both source and destination children inside the MorphBox are laid out
        // at their own sizes without scaling.
        final srcInFlyer = find.descendant(
          of: morphFinder,
          matching: find.byKey(const ValueKey('src-child')),
        );
        final destInFlyer = find.descendant(
          of: morphFinder,
          matching: find.byKey(const ValueKey('dest-child')),
        );
        expect(srcInFlyer, findsOneWidget);
        expect(destInFlyer, findsOneWidget);
        expect(tester.getSize(srcInFlyer), const Size(80, 60));
        expect(tester.getSize(destInFlyer), const Size(260, 200));

        Future<void> scrubTo(double progress) async {
          controller.value = progress;
          await tester.pump(const Duration(milliseconds: 16));
        }

        // At progress 0.175: source opacity ~0.5, dest opacity 0.
        await scrubTo(0.175);
        expect(flightNode.pose['scaleX'], 1.0);
        expect(flightNode.pose['scaleY'], 1.0);
        expect(_morphFadeOpacityOf(tester, srcInFlyer), closeTo(0.5, 1e-3));
        expect(_morphFadeOpacityOf(tester, destInFlyer), closeTo(0.0, 1e-3));

        // At progress 0.35: source opacity 0, dest opacity 0.
        await scrubTo(0.35);
        expect(flightNode.pose['scaleX'], 1.0);
        expect(flightNode.pose['scaleY'], 1.0);
        expect(_morphFadeOpacityOf(tester, srcInFlyer), closeTo(0.0, 1e-3));
        expect(_morphFadeOpacityOf(tester, destInFlyer), closeTo(0.0, 1e-3));

        // At progress 0.5: size and corner radii are halfway between from and to.
        await scrubTo(0.5);
        final midBounds = morphBoxBoundsOf(morphRender)!;
        expect(midBounds.rect.width, closeTo(170, 1.0));
        expect(midBounds.rect.height, closeTo(130, 1.0));
        expect(midBounds.radius.topLeft.x, closeTo(16, 0.5));
        expect(midBounds.radius.topRight.x, closeTo(14, 0.5));
        expect(midBounds.radius.bottomRight.x, closeTo(10, 0.5));
        expect(midBounds.radius.bottomLeft.x, closeTo(6, 0.5));

        // At progress 0.675: source opacity 0, dest opacity ~0.5.
        await scrubTo(0.675);
        expect(flightNode.pose['scaleX'], 1.0);
        expect(flightNode.pose['scaleY'], 1.0);
        expect(_morphFadeOpacityOf(tester, srcInFlyer), closeTo(0.0, 1e-3));
        expect(_morphFadeOpacityOf(tester, destInFlyer), closeTo(0.5, 1e-3));

        // At progress 1.0 (before status completes): dest opacity 1.0, target size & radii.
        await scrubTo(1.0);
        expect(_morphFadeOpacityOf(tester, srcInFlyer), closeTo(0.0, 1e-3));
        expect(_morphFadeOpacityOf(tester, destInFlyer), closeTo(1.0, 1e-3));
        final endBounds = morphBoxBoundsOf(morphRender)!;
        expect(endBounds.rect.width, closeTo(260, 1.0));
        expect(endBounds.rect.height, closeTo(200, 1.0));
        expect(endBounds.radius.topLeft.x, closeTo(24, 0.5));
        expect(endBounds.radius.topRight.x, closeTo(20, 0.5));
        expect(endBounds.radius.bottomRight.x, closeTo(12, 0.5));
        expect(endBounds.radius.bottomLeft.x, closeTo(4, 0.5));
      },
    );

    testWidgets(
      'mid-flight retargeting (reverse pop) preserves morph mode, morphColor, and scaleX/scaleY == 1',
      (tester) async {
        final flightKey = GlobalKey<RouteFlightState>();
        await tester.pumpWidget(
          _MorphSpotPairApp(
            flightKey: flightKey,
            morphColor: const Color(0xFFFAFAFA),
          ),
        );
        await tester.pump();

        // Start timed morph flight A -> B.
        await tester.tap(find.byKey(const ValueKey('open')));
        await tester.pump();
        for (var i = 0; i < 8; i += 1) {
          await tester.pump(const Duration(milliseconds: 16));
        }

        expect(flightKey.currentState!.isFlying('card'), isTrue);
        expect(
          flightKey.currentState!.flightState('card'),
          const TimedFlight(ms: 360),
        );
        final morphBefore = tester.widget<MorphBox>(find.byType(MorphBox));
        expect(morphBefore.color, const Color(0xFFFAFAFA));

        // Mid-flight pop calls fly('card', ms: 320) WITHOUT morph: true —
        // active morph flight must preserve morph mode and morphColor.
        await tester.tap(find.byKey(const ValueKey('back')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));

        expect(
          flightKey.currentState!.flightState('card'),
          const RetargetingFlight(ms: 320),
        );
        final morphAfter = tester.widget<MorphBox>(find.byType(MorphBox));
        expect(morphAfter.color, const Color(0xFFFAFAFA));
        expect(morphAfter.node.pose['scaleX'], 1.0);
        expect(morphAfter.node.pose['scaleY'], 1.0);

        // Settle back to A and verify flight lands cleanly.
        for (var i = 0; i < 60; i += 1) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(flightKey.currentState!.isFlying('card'), isFalse);
      },
    );

    testWidgets(
      'explicit retarget(toRect:) on active morph flight preserves morph mode',
      (tester) async {
        final flightKey = GlobalKey<RouteFlightState>();
        await tester.pumpWidget(_MorphSpotPairApp(flightKey: flightKey));
        await tester.pump();

        await tester.tap(find.byKey(const ValueKey('open')));
        await tester.pump();
        for (var i = 0; i < 6; i += 1) {
          await tester.pump(const Duration(milliseconds: 16));
        }

        const customRect = Rect.fromLTWH(320, 220, 180, 120);
        final done = flightKey.currentState!.retarget(
          'card',
          toRect: customRect,
          ms: 240,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));

        expect(find.byType(MorphBox), findsOneWidget);
        final node = tester.widget<MorphBox>(find.byType(MorphBox)).node;
        expect(node.pose['scaleX'], 1.0);
        expect(node.pose['scaleY'], 1.0);

        for (var i = 0; i < 60; i += 1) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await done;
        expect(flightKey.currentState!.isFlying('card'), isFalse);
      },
    );

    testWidgets('reduced motion morph flight lands cleanly without error', (
      tester,
    ) async {
      final flightKey = GlobalKey<RouteFlightState>();
      await tester.pumpWidget(
        _MorphSpotPairApp(flightKey: flightKey, policy: MotionPolicy.reduced),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pump();
      for (var i = 0; i < 10; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(flightKey.currentState!.isFlying('card'), isFalse);
    });
  });

  group('checkScene MorphBox tracking', () {
    testWidgets('reports clean: true on a smooth standalone MorphBox', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _StandaloneMorphScene(),
        SceneScript.parse('{"steps": [{"tap": {"key": "go"}}, {"wait": 500}]}'),
      );
      expect(report.clean, isTrue, reason: '$report');
      expect(report.nodes, 1);
      expect(report.moved, 1);
      expect(report.jumps, isEmpty);
      expect(report.findings, isEmpty);
    });

    testWidgets('reports clean: true on a smooth morphing RouteFlight', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _MorphSpotPairApp(),
        SceneScript.parse(
          '{"steps": [{"tap": {"key": "open"}}, {"wait": 500}]}',
        ),
      );
      expect(report.clean, isTrue, reason: '$report');
      expect(report.nodes, 1);
      expect(report.moved, 1);
      expect(report.jumps, isEmpty);
      expect(report.findings, isEmpty);
    });

    testWidgets('flags a sudden single-frame MorphBox size jump', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _StandaloneMorphScene(jumpSize: true),
        SceneScript.parse('{"steps": [{"tap": {"key": "go"}}, {"wait": 450}]}'),
      );
      expect(report.clean, isFalse);
      expect(
        report.jumps.any((line) => line.contains('drawn size jumps')),
        isTrue,
        reason: 'expected drawn size jump, got: $report',
      );
    });

    testWidgets('flags a sudden single-frame MorphBox radius jump', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _StandaloneMorphScene(jumpRadius: true),
        SceneScript.parse('{"steps": [{"tap": {"key": "go"}}, {"wait": 450}]}'),
      );
      expect(report.clean, isFalse);
      expect(
        report.jumps.any((line) => line.contains('drawn radius jumps')),
        isTrue,
        reason: 'expected drawn radius jump, got: $report',
      );
    });
  });
}
