import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

/// A grid page with a small cover, and an album page with the same cover large, a slide apart.
class _Albums extends StatefulWidget {
  const _Albums();

  @override
  State<_Albums> createState() => _AlbumsState();
}

class _AlbumsState extends State<_Albums> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  static Widget _cover(double size) => ColoredBox(
    color: const Color(0xFFCC3344),
    child: SizedBox(width: size, height: size),
  );

  Route<void> _album() => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, _, _) => Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xFFFFFFFF))),
        Positioned(
          left: 200,
          top: 240,
          child: FlightSpot(tag: 'cover', child: _cover(160)),
        ),
        Positioned(
          right: 0,
          top: 0,
          child: GestureDetector(
            key: const ValueKey('back'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              RouteFlight.of(context).fly('cover', ms: 400);
              Navigator.of(context).pop();
            },
            child: const SizedBox(width: 60, height: 60),
          ),
        ),
      ],
    ),
    transitionsBuilder: (context, animation, _, child) => FractionalTranslation(
      translation: Offset(0, 1 - animation.value),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: RouteFlight(
        engine: engine,
        child: Navigator(
          key: _navigator,
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            pageBuilder: (context, _, _) => Stack(
              children: [
                Positioned(
                  left: 20,
                  top: 20,
                  child: FlightSpot(tag: 'cover', child: _cover(60)),
                ),
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: GestureDetector(
                    key: const ValueKey('open'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      RouteFlight.of(context)
                          .fly('cover', ms: 400, arcHeight: 40);
                      Navigator.of(context).push(_album());
                    },
                    child: const SizedBox(width: 60, height: 60),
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

class _SpringRoute extends GerakPageRoute<void> {
  @override
  Duration get transitionDuration => const Duration(milliseconds: 240);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 240);

  @override
  TickerFuture didPush() {
    final future = super.didPush();
    _fly(reverse: false);
    return future;
  }

  @override
  bool didPop(void result) {
    final popped = super.didPop(result);
    if (popped) _fly(reverse: true);
    return popped;
  }

  void _fly({required bool reverse}) {
    final nav = navigator?.context;
    if (nav == null) return;
    RouteFlight.of(nav).fly(
      'spring-badge',
      route: this,
      reverse: reverse,
      arcHeight: 60,
      stiffness: 320,
      damping: 36,
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => const Stack(
    children: [
      Positioned(
        left: 220,
        top: 200,
        child: FlightSpot(
          tag: 'spring-badge',
          child: SizedBox(width: 80, height: 80),
        ),
      ),
    ],
  );
}

void main() {
  testWidgets(
    'a cover flies to its page and back, and the check finds no fault',
    (tester) async {
      final report = await checkScene(
        tester,
        () => const _Albums(),
        SceneScript.parse('''
{"steps": [{"tap": {"key": "open"}}, {"wait": 700}, {"tap": {"key": "back"}}, {"wait": 700}],
 "settle": 500}'''),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.jumps, isEmpty, reason: '$report');
      expect(
        find.byType(Moved),
        findsNothing,
        reason: 'every flyer has landed',
      );
    },
  );

  testWidgets('while it flies, both spots keep their room but hide the cover', (
    tester,
  ) async {
    final binding = tester.binding;
    FrameClock.debugNowOverride = () =>
        binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
    addTearDown(() => FrameClock.debugNowOverride = null);
    await tester.pumpWidget(const _Albums());
    await tester.tap(find.byKey(const ValueKey('open')));
    for (var i = 0; i < 12; i += 1) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final spots = tester.widgetList<Visibility>(
      find.descendant(
        of: find.byType(FlightSpot, skipOffstage: false),
        matching: find.byType(Visibility, skipOffstage: false),
      ),
    );
    expect(spots, hasLength(2));
    expect(spots.every((v) => !v.visible), isTrue);
    final flyer = tester.widget<Moved>(find.byType(Moved));
    expect(flyer.node.pose['x'], greaterThan(10), reason: 'on its way');

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(Moved), findsNothing);
    final album = tester.getTopLeft(
      find.byType(FlightSpot, skipOffstage: false).last,
    );
    expect(album, const Offset(200, 240));
  });

  testWidgets(
    'animation-driven flight tracks route progress and lands cleanly',
    (tester) async {
      final binding = tester.binding;
      FrameClock.debugNowOverride = () =>
          binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
      addTearDown(() => FrameClock.debugNowOverride = null);
      final navKey = GlobalKey<NavigatorState>();
      final controller = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 300),
      );
      addTearDown(controller.dispose);
      final writer = WidgetWriter();
      final engine = createEngine<GerakNode>(
        clock: FrameClock(),
        writer: writer,
      );
      addTearDown(engine.dispose);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(800, 600)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: RouteFlight(
              engine: engine,
              child: Navigator(
                key: navKey,
                onGenerateRoute: (_) => PageRouteBuilder<void>(
                  transitionDuration: Duration.zero,
                  pageBuilder: (_, _, _) => const Stack(
                    children: [
                      Positioned(
                        left: 20,
                        top: 20,
                        child: FlightSpot(
                          tag: 'badge',
                          child: SizedBox(width: 40, height: 40),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      RouteFlight.of(navKey.currentContext!)
          .fly('badge', animation: controller, arcHeight: 20);
      navKey.currentState!.push<void>(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => const Stack(
            children: [
              Positioned(
                left: 220,
                top: 20,
                child: FlightSpot(
                  tag: 'badge',
                  child: SizedBox(width: 80, height: 80),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(Moved), findsOneWidget);

      controller.value = 0.5;
      await tester.pump(const Duration(milliseconds: 16));
      final mid = tester.widget<Moved>(find.byType(Moved));
      expect(mid.node.pose['x'], closeTo(100, 1.0));
      expect(mid.node.pose['y'], lessThan(0));

      controller.value = 1.0;
      await controller.forward(from: 1.0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(Moved), findsNothing);
    },
  );

  testWidgets('route-bound spring flight flies both on didPush and didPop', (
    tester,
  ) async {
    final binding = tester.binding;
    FrameClock.debugNowOverride = () =>
        binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
    addTearDown(() => FrameClock.debugNowOverride = null);
    final navKey = GlobalKey<NavigatorState>();
    final writer = WidgetWriter();
    final engine = createEngine<GerakNode>(clock: FrameClock(), writer: writer);
    addTearDown(engine.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(800, 600)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: RouteFlight(
            engine: engine,
            child: Navigator(
              key: navKey,
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                transitionDuration: Duration.zero,
                pageBuilder: (_, _, _) => const Stack(
                  children: [
                    Positioned(
                      left: 20,
                      top: 200,
                      child: FlightSpot(
                        tag: 'spring-badge',
                        child: SizedBox(width: 40, height: 40),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Push: flies right (+x) along arc (-y) and lands after spring settles.
    navKey.currentState!.push<void>(_SpringRoute());
    for (var i = 0; i < 8; i += 1) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(Moved), findsOneWidget);
    final pushMid = tester.widget<Moved>(find.byType(Moved));
    expect(pushMid.node.pose['x'], greaterThan(10));
    expect(pushMid.node.pose['y'], lessThan(-5));

    for (var i = 0; i < 40; i += 1) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(Moved), findsNothing);

    // Pop: flies left (-x) from pushed route back to home along arc (-y).
    navKey.currentState!.pop();
    for (var i = 0; i < 8; i += 1) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(Moved), findsOneWidget);
    final popMid = tester.widget<Moved>(find.byType(Moved));
    expect(popMid.node.pose['x'], lessThan(-10));
    expect(popMid.node.pose['y'], lessThan(-5));

    for (var i = 0; i < 40; i += 1) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(Moved), findsNothing);
  });

  testWidgets(
    'animation-driven flight smooths via spring token and settles cleanly',
    (tester) async {
      final binding = tester.binding;
      FrameClock.debugNowOverride = () =>
          binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
      addTearDown(() => FrameClock.debugNowOverride = null);
      final navKey = GlobalKey<NavigatorState>();
      final controller = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 200),
      );
      addTearDown(controller.dispose);
      final writer = WidgetWriter();
      final engine = createEngine<GerakNode>(
        clock: FrameClock(),
        writer: writer,
      );
      addTearDown(engine.dispose);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(800, 600)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: RouteFlight(
              engine: engine,
              child: Navigator(
                key: navKey,
                onGenerateRoute: (_) => PageRouteBuilder<void>(
                  transitionDuration: Duration.zero,
                  pageBuilder: (_, _, _) => const Stack(
                    children: [
                      Positioned(
                        left: 20,
                        top: 20,
                        child: FlightSpot(
                          tag: 'spring-token',
                          child: SizedBox(width: 40, height: 40),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      RouteFlight.of(navKey.currentContext!).fly(
        'spring-token',
        animation: controller,
        spring: GerakMotion.standardDefaults.spatial.fast,
      );
      navKey.currentState!.push<void>(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => const Stack(
            children: [
              Positioned(
                left: 220,
                top: 20,
                child: FlightSpot(
                  tag: 'spring-token',
                  child: SizedBox(width: 80, height: 80),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(Moved), findsOneWidget);

      // Jump route animation to completion: spring trails behind and does not land on the first frame.
      controller.value = 1.0;
      await controller.forward(from: 1.0);
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(Moved), findsOneWidget);
      final trailing = tester.widget<Moved>(find.byType(Moved));
      expect(trailing.node.pose['x'], greaterThan(0));
      expect(trailing.node.pose['x'], lessThan(195));

      for (var i = 0; i < 40; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(Moved), findsNothing);
    },
  );

  testWidgets(
    'explicit stiffness and damping override spring fields in flight',
    (tester) async {
      final binding = tester.binding;
      FrameClock.debugNowOverride = () =>
          binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
      addTearDown(() => FrameClock.debugNowOverride = null);

      Future<double> sampleXAfterJump({
        double? stiffness,
        double? damping,
      }) async {
        final navKey = GlobalKey<NavigatorState>();
        final controller = AnimationController(
          vsync: tester,
          duration: const Duration(milliseconds: 200),
        );
        addTearDown(controller.dispose);
        final writer = WidgetWriter();
        final engine = createEngine<GerakNode>(
          clock: FrameClock(),
          writer: writer,
        );
        addTearDown(engine.dispose);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: RouteFlight(
                engine: engine,
                child: Navigator(
                  key: navKey,
                  onGenerateRoute: (_) => PageRouteBuilder<void>(
                    transitionDuration: Duration.zero,
                    pageBuilder: (_, _, _) => const Stack(
                      children: [
                        Positioned(
                          left: 20,
                          top: 20,
                          child: FlightSpot(
                            tag: 'override-badge',
                            child: SizedBox(width: 40, height: 40),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        RouteFlight.of(navKey.currentContext!).fly(
          'override-badge',
          animation: controller,
          spring: GerakMotion.standardDefaults.spatial.fast,
          stiffness: stiffness,
          damping: damping,
        );
        navKey.currentState!.push<void>(
          PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            pageBuilder: (_, _, _) => const Stack(
              children: [
                Positioned(
                  left: 220,
                  top: 20,
                  child: FlightSpot(
                    tag: 'override-badge',
                    child: SizedBox(width: 80, height: 80),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        controller.value = 1.0;
        await controller.forward(from: 1.0);
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));
        final flyer = tester.widget<Moved>(find.byType(Moved));
        final sampledX = flyer.node.pose['x']!;

        for (var i = 0; i < 80; i += 1) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(find.byType(Moved), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        return sampledX;
      }

      final fastX = await sampleXAfterJump();
      final overriddenSlowX = await sampleXAfterJump(
        stiffness: 120,
        damping: 22,
      );

      expect(overriddenSlowX, lessThan(fastX));
    },
  );

  for (final scrubbed in [false, true]) {
    final kind = scrubbed ? 'route-driven' : 'timed';

    testWidgets('a $kind flight does not travel under reduced motion', (
      tester,
    ) async {
      final stage = GerakStage(policy: MotionPolicy.reduced);
      addTearDown(stage.dispose);
      final navigator = GlobalKey<NavigatorState>();
      final flyer = GlobalKey();
      Widget page(Offset at) => Stack(
        children: [
          Positioned(
            left: at.dx,
            top: at.dy,
            child: const FlightSpot(
              tag: 'dot',
              child: SizedBox(width: 60, height: 60),
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(800, 600)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: RouteFlight(
              engine: stage.engine,
              child: Navigator(
                key: navigator,
                onGenerateRoute: (_) => PageRouteBuilder<void>(
                  pageBuilder: (_, _, _) => page(Offset.zero),
                ),
              ),
            ),
          ),
        ),
      );
      final route = PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) => page(const Offset(500, 400)),
      );
      void fly() {
        RouteFlight.of(navigator.currentContext!).fly(
          'dot',
          ms: 300,
          animation: scrubbed ? route.animation : null,
          route: scrubbed ? route : null,
          flyer: (_) => SizedBox.expand(key: flyer),
        );
      }

      if (!scrubbed) fly();
      navigator.currentState!.push(route);
      if (scrubbed) fly();

      final drawnAt = <double>{};
      for (var i = 0; i < 30; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
        final box = flyer.currentContext?.findRenderObject() as RenderBox?;
        if (box != null) drawnAt.add(box.localToGlobal(Offset.zero).dx);
      }
      expect(drawnAt, isNotEmpty);
      if (scrubbed) expect(drawnAt, contains(500));
      expect(drawnAt.difference({0, 500}), isEmpty);
      await tester.pumpAndSettle();
      expect(flyer.currentContext, isNull);
    });
  }
}
