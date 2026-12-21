import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/flight.dart'
    show
        FlightState,
        LandedFlight,
        LocatingFlight,
        RetargetingFlight,
        ScrubbedFlight,
        TimedFlight;
import 'package:gerak_flutter/testing.dart';

String _describeFlightState(FlightState state) => switch (state) {
  LocatingFlight() => 'locating',
  TimedFlight(:final ms) => 'timed:$ms',
  ScrubbedFlight(:final reverse, :final smoothed) =>
    'scrubbed:$reverse:$smoothed',
  RetargetingFlight(:final ms) => 'retargeting:$ms',
  LandedFlight() => 'landed',
};

class _ScrubReversalRoute extends GerakPageRoute<void> {
  final Object tag;

  _ScrubReversalRoute({required this.tag});

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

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

  // Deliberately calls fly() WITHOUT skipIfFlying to exercise Case 1
  // same-route scrubbed reversal.
  void _fly({required bool reverse}) {
    final nav = navigator?.context;
    if (nav == null) return;
    RouteFlight.of(nav).fly(
      tag,
      route: this,
      reverse: reverse,
      arcHeight: 40,
      stiffness: 320,
      damping: 36,
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Stack(
    children: [
      const Positioned.fill(child: ColoredBox(color: Color(0xFFFFFFFF))),
      Positioned(
        left: 220,
        top: 220,
        child: FlightSpot(
          tag: tag,
          child: const ColoredBox(
            color: Color(0xFF2266CC),
            child: SizedBox(width: 120, height: 120),
          ),
        ),
      ),
      Positioned(
        right: 0,
        top: 0,
        child: GestureDetector(
          key: const ValueKey('back'),
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).pop(),
          child: const SizedBox(width: 80, height: 80),
        ),
      ),
    ],
  );
}

class _ScrubReversalApp extends StatefulWidget {
  final GlobalKey<NavigatorState>? navigatorKey;
  const _ScrubReversalApp({this.navigatorKey});

  @override
  State<_ScrubReversalApp> createState() => _ScrubReversalAppState();
}

class _ScrubReversalAppState extends State<_ScrubReversalApp> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  late final _navKey = widget.navigatorKey ?? GlobalKey<NavigatorState>();

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: RouteFlight(
        engine: engine,
        child: Navigator(
          key: _navKey,
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            pageBuilder: (context, _, _) => Stack(
              children: [
                const Positioned(
                  left: 20,
                  top: 20,
                  child: FlightSpot(
                    tag: 'badge',
                    child: ColoredBox(
                      color: Color(0xFF2266CC),
                      child: SizedBox(width: 48, height: 48),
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
                      Navigator.of(context)
                          .push<void>(_ScrubReversalRoute(tag: 'badge'));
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

class _TimedRetargetApp extends StatefulWidget {
  final GlobalKey<NavigatorState>? navigatorKey;
  const _TimedRetargetApp({this.navigatorKey});

  @override
  State<_TimedRetargetApp> createState() => _TimedRetargetAppState();
}

class _TimedRetargetAppState extends State<_TimedRetargetApp> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
  );
  late final _navKey = widget.navigatorKey ?? GlobalKey<NavigatorState>();

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  static Widget _box(double size, Color color) => ColoredBox(
    color: color,
    child: SizedBox(width: size, height: size),
  );

  Route<void> _pageB() => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, _, _) => Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xFFFFFFFF))),
        Positioned(
          left: 240,
          top: 260,
          child: FlightSpot(
            tag: 'cover',
            child: _box(140, const Color(0xFFCC3344)),
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          child: GestureDetector(
            key: const ValueKey('back'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              RouteFlight.of(context).fly('cover', ms: 380);
              Navigator.of(context).pop();
            },
            child: const SizedBox(width: 80, height: 80),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          child: GestureDetector(
            key: const ValueKey('to-c'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              RouteFlight.of(context).fly('cover', ms: 360);
              Navigator.of(context).push<void>(_pageC());
            },
            child: const SizedBox(width: 80, height: 80),
          ),
        ),
      ],
    ),
    transitionsBuilder: (context, animation, _, child) => FractionalTranslation(
      translation: Offset(0, 1 - animation.value),
      child: child,
    ),
  );

  Route<void> _pageC() => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (context, _, _) => Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xFFF5F5F5))),
        Positioned(
          left: 480,
          top: 80,
          child: FlightSpot(
            tag: 'cover',
            child: _box(90, const Color(0xFF33AA55)),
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
        engine: engine,
        child: Navigator(
          key: _navKey,
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            pageBuilder: (context, _, _) => Stack(
              children: [
                Positioned(
                  left: 20,
                  top: 20,
                  child: FlightSpot(
                    tag: 'cover',
                    child: _box(60, const Color(0xFFCC3344)),
                  ),
                ),
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: GestureDetector(
                    key: const ValueKey('open'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      RouteFlight.of(context)
                          .fly('cover', ms: 420, arcHeight: 40);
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

class _ExplicitRetargetApp extends StatefulWidget {
  final GlobalKey<NavigatorState>? navigatorKey;
  final bool reduced;
  const _ExplicitRetargetApp({this.navigatorKey, this.reduced = false});

  @override
  State<_ExplicitRetargetApp> createState() => _ExplicitRetargetAppState();
}

class _ExplicitRetargetAppState extends State<_ExplicitRetargetApp> {
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(
    clock: FrameClock(),
    writer: writer,
    policy: widget.reduced ? MotionPolicy.reduced : MotionPolicy.full,
  );
  late final _navKey = widget.navigatorKey ?? GlobalKey<NavigatorState>();

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: RouteFlight(
        engine: engine,
        child: Navigator(
          key: _navKey,
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            pageBuilder: (context, _, _) => Stack(
              children: [
                const Positioned(
                  left: 20,
                  top: 20,
                  child: FlightSpot(
                    tag: 'card',
                    child: ColoredBox(
                      color: Color(0xFFDD4422),
                      child: SizedBox(width: 50, height: 50),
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
                      RouteFlight.of(context).fly('card', ms: 500);
                      Navigator.of(context).push<void>(
                        PageRouteBuilder<void>(
                          transitionDuration: Duration.zero,
                          pageBuilder: (context, _, _) => Stack(
                            children: [
                              const Positioned.fill(
                                child: ColoredBox(color: Color(0xFFFFFFFF)),
                              ),
                              const Positioned(
                                left: 260,
                                top: 260,
                                child: FlightSpot(
                                  tag: 'card',
                                  child: ColoredBox(
                                    color: Color(0xFFDD4422),
                                    child: SizedBox(width: 120, height: 120),
                                  ),
                                ),
                              ),
                              const Positioned(
                                left: 520,
                                top: 60,
                                child: FlightSpot(
                                  tag: 'dock',
                                  child: ColoredBox(
                                    color: Color(0xFF228855),
                                    child: SizedBox(width: 80, height: 80),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                top: 0,
                                child: GestureDetector(
                                  key: const ValueKey('retarget-tag'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    RouteFlight.of(context).retarget(
                                      'card',
                                      toTag: 'dock',
                                      ms: 320,
                                      arcHeight: 24,
                                    );
                                  },
                                  child: const SizedBox(width: 60, height: 60),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: GestureDetector(
                                  key: const ValueKey('retarget-rect'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    RouteFlight.of(context).retarget(
                                      'card',
                                      toRect: const Rect.fromLTWH(
                                        440,
                                        340,
                                        100,
                                        100,
                                      ),
                                      ms: 320,
                                      arcHeight: 20,
                                    );
                                  },
                                  child: const SizedBox(width: 60, height: 60),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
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

void main() {
  testWidgets(
    'FlightState transitions cover all five sealed variants exhaustively',
    (tester) async {
      final binding = tester.binding;
      FrameClock.debugNowOverride = () =>
          binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
      addTearDown(() => FrameClock.debugNowOverride = null);

      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_TimedRetargetApp(navigatorKey: navKey));
      final flights = RouteFlight.of(navKey.currentContext!);

      expect(flights.flightState('cover'), isNull);

      // Start timed flight: immediately LocatingFlight before page B mounts.
      FlightState? observedOnDone;
      final firstFuture = flights.fly('cover', ms: 400).then((_) {
        observedOnDone = flights.flightState('cover');
      });
      expect(flights.flightState('cover'), const LocatingFlight());
      expect(_describeFlightState(flights.flightState('cover')!), 'locating');

      navKey.currentState!.push<void>(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => const Stack(
            children: [
              Positioned(
                left: 240,
                top: 240,
                child: FlightSpot(
                  tag: 'cover',
                  child: SizedBox(width: 120, height: 120),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      final timedState = flights.flightState('cover');
      expect(timedState, const TimedFlight(ms: 400));
      expect(_describeFlightState(timedState!), 'timed:400.0');

      // Retarget mid-flight -> RetargetingFlight.
      final retargetFuture = flights.retarget(
        'cover',
        toRect: const Rect.fromLTWH(400, 100, 90, 90),
        ms: 250,
      );
      final retargetState = flights.flightState('cover');
      expect(retargetState, const RetargetingFlight(ms: 250));
      expect(_describeFlightState(retargetState!), 'retargeting:250.0');

      // Run until landed.
      for (var i = 0; i < 120 && flights.isFlying('cover'); i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await firstFuture;
      await retargetFuture;

      expect(observedOnDone, const LandedFlight());
      expect(_describeFlightState(observedOnDone!), 'landed');
      expect(flights.flightState('cover'), isNull);

      // Now verify ScrubbedFlight forward and reversed.
      final route = _ScrubReversalRoute(tag: 'cover');
      navKey.currentState!.push<void>(route);
      expect(flights.flightState('cover'), const LocatingFlight());

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final forwardScrub = flights.flightState('cover');
      expect(
        forwardScrub,
        const ScrubbedFlight(reverse: false, smoothed: true),
      );
      expect(_describeFlightState(forwardScrub!), 'scrubbed:false:true');

      // Pop mid-flight -> reversed ScrubbedFlight without recreating element.
      for (var i = 0; i < 6; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      navKey.currentState!.pop();
      final reverseScrub = flights.flightState('cover');
      expect(reverseScrub, const ScrubbedFlight(reverse: true, smoothed: true));
      expect(_describeFlightState(reverseScrub!), 'scrubbed:true:true');

      for (var i = 0; i < 80 && flights.isFlying('cover'); i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(flights.flightState('cover'), isNull);
    },
  );

  testWidgets(
    'same-route scrubbed reversal at 120 ms keeps element and has zero jumps',
    (tester) async {
      final binding = tester.binding;
      FrameClock.debugNowOverride = () =>
          binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
      addTearDown(() => FrameClock.debugNowOverride = null);

      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_ScrubReversalApp(navigatorKey: navKey));
      final flights = RouteFlight.of(navKey.currentContext!);

      await tester.tap(find.byKey(const ValueKey('open')));
      for (var i = 0; i < 7; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(Moved), findsOneWidget);
      final beforeMoved = tester.widget<Moved>(find.byType(Moved));
      final beforeX = beforeMoved.node.pose['x']!;
      expect(beforeX, greaterThan(5));
      expect(
        flights.flightState('badge'),
        const ScrubbedFlight(reverse: false, smoothed: true),
      );

      // Pop 120 ms into the push; _ScrubReversalRoute calls fly() without skipIfFlying.
      navKey.currentState!.pop();
      await tester.pump(const Duration(milliseconds: 16));

      expect(find.byType(Moved), findsOneWidget);
      final afterMoved = tester.widget<Moved>(find.byType(Moved));
      expect(
        identical(beforeMoved.node, afterMoved.node),
        isTrue,
        reason: 'same flight element continues in reverse without recreation',
      );
      expect(
        flights.flightState('badge'),
        const ScrubbedFlight(reverse: true, smoothed: true),
      );
      // One frame after reversing, position stays continuous near beforeX.
      expect((afterMoved.node.pose['x']! - beforeX).abs(), lessThan(40));

      for (var i = 0; i < 80; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(Moved), findsNothing);
      expect(flights.flightState('badge'), isNull);
    },
  );

  testWidgets(
    'checkScene reports zero jumps on scrubbed route push popped 120 ms later',
    (tester) async {
      final report = await checkScene(
        tester,
        () => const _ScrubReversalApp(),
        SceneScript.parse('''
{"steps": [
  {"tap": {"key": "open"}},
  {"wait": 120},
  {"tap": {"key": "back"}},
  {"wait": 900}
],
 "settle": 800}'''),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.jumps, isEmpty, reason: '$report');
      expect(find.byType(Moved), findsNothing);
    },
  );

  testWidgets(
    'timed flight interrupted mid-flight preserves element and glides cleanly back',
    (tester) async {
      final binding = tester.binding;
      FrameClock.debugNowOverride = () =>
          binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
      addTearDown(() => FrameClock.debugNowOverride = null);

      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_TimedRetargetApp(navigatorKey: navKey));
      final flights = RouteFlight.of(navKey.currentContext!);

      await tester.tap(find.byKey(const ValueKey('open')));
      for (var i = 0; i < 8; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(Moved), findsOneWidget);
      final beforeMoved = tester.widget<Moved>(find.byType(Moved));
      final midX = beforeMoved.node.pose['x']!;
      expect(midX, greaterThan(10));
      expect(midX, lessThan(200));

      // Interrupt mid-flight by tapping back (calls fly('cover') + pop()).
      await tester.tap(find.byKey(const ValueKey('back')));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));

      expect(find.byType(Moved), findsOneWidget);
      final afterMoved = tester.widget<Moved>(find.byType(Moved));
      expect(
        identical(beforeMoved.node, afterMoved.node),
        isTrue,
        reason: 'timed retarget preserves the live flight element',
      );
      expect(flights.flightState('cover'), const RetargetingFlight(ms: 380));

      // Wait for retargeted spring to land cleanly back at origin.
      for (var i = 0; i < 120; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(Moved), findsNothing);
      expect(flights.flightState('cover'), isNull);
    },
  );

  testWidgets(
    'checkScene reports zero jumps when timed flight is retargeted mid-flight',
    (tester) async {
      final backReport = await checkScene(
        tester,
        () => const _TimedRetargetApp(),
        SceneScript.parse('''
{"steps": [
  {"tap": {"key": "open"}},
  {"wait": 120},
  {"tap": {"key": "back"}},
  {"wait": 1500}
],
 "settle": 1200}'''),
      );
      expect(backReport.errors, isEmpty, reason: '$backReport');
      expect(backReport.jumps, isEmpty, reason: '$backReport');
      expect(find.byType(Moved), findsNothing);

      final pushReport = await checkScene(
        tester,
        () => const _TimedRetargetApp(),
        SceneScript.parse('''
{"steps": [
  {"tap": {"key": "open"}},
  {"wait": 140},
  {"tap": {"key": "to-c"}},
  {"wait": 1500}
],
 "settle": 1200}'''),
      );
      expect(pushReport.errors, isEmpty, reason: '$pushReport');
      expect(pushReport.jumps, isEmpty, reason: '$pushReport');
      expect(find.byType(Moved), findsNothing);
    },
  );

  testWidgets(
    'retarget(toTag) and retarget(toRect) redirect mid-flight cleanly and validate arguments',
    (tester) async {
      final binding = tester.binding;
      FrameClock.debugNowOverride = () =>
          binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
      addTearDown(() => FrameClock.debugNowOverride = null);

      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_ExplicitRetargetApp(navigatorKey: navKey));
      final flights = RouteFlight.of(navKey.currentContext!);

      // Validation: neither or both throws ArgumentError.
      expect(() => flights.retarget('card'), throwsArgumentError);
      expect(
        () => flights.retarget(
          'card',
          toTag: 'dock',
          toRect: const Rect.fromLTWH(0, 0, 10, 10),
        ),
        throwsArgumentError,
      );

      // No active flight: returns immediately.
      await flights.retarget(
        'card',
        toRect: const Rect.fromLTWH(10, 10, 20, 20),
      );
      expect(flights.isFlying('card'), isFalse);

      // 1. Retarget to named FlightSpot ('dock').
      await tester.tap(find.byKey(const ValueKey('open')));
      for (var i = 0; i < 8; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(Moved), findsOneWidget);
      final beforeTagMoved = tester.widget<Moved>(find.byType(Moved));
      final midTagX = beforeTagMoved.node.pose['x']!;

      final retargetTagFuture = flights.retarget(
        'card',
        toTag: 'dock',
        ms: 300,
        arcHeight: 24,
      );
      expect(flights.flightState('card'), const RetargetingFlight(ms: 300));
      await tester.pump(const Duration(milliseconds: 16));
      final afterTagMoved = tester.widget<Moved>(find.byType(Moved));
      expect(identical(beforeTagMoved.node, afterTagMoved.node), isTrue);
      // Continuous position right after retarget (no jump to origin or dock).
      expect((afterTagMoved.node.pose['x']! - midTagX).abs(), lessThan(45));

      // The destination spot ('dock') hides while the flyer approaches it.
      final dockVisibility = tester.widget<Visibility>(
        find.descendant(
          of: find.byWidgetPredicate((w) => w is FlightSpot && w.tag == 'dock'),
          matching: find.byType(Visibility, skipOffstage: false),
        ),
      );
      expect(dockVisibility.visible, isFalse);

      // Wait for landing at dock (520, 60, 80, 80) from (20, 20, 50, 50).
      for (var i = 0; i < 120 && flights.isFlying('card'); i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();
      await retargetTagFuture;
      expect(beforeTagMoved.node.pose['x'], closeTo(500, 1.0));
      expect(beforeTagMoved.node.pose['y'], closeTo(40, 1.0));
      expect(find.byType(Moved), findsNothing);

      // After landing, dock spot reveals its child again.
      final dockAfter = tester.widget<Visibility>(
        find.descendant(
          of: find.byWidgetPredicate((w) => w is FlightSpot && w.tag == 'dock'),
          matching: find.byType(Visibility, skipOffstage: false),
        ),
      );
      expect(dockAfter.visible, isTrue);

      // Pop back to home so we can test retarget(toRect: ...).
      navKey.currentState!.pop();
      await tester.pump();
      await tester.pump();

      // 2. Retarget to explicit Rect.
      await tester.tap(find.byKey(const ValueKey('open')));
      for (var i = 0; i < 8; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final beforeRectMoved = tester.widget<Moved>(find.byType(Moved));
      const destRect = Rect.fromLTWH(440, 340, 100, 100);
      final retargetRectFuture = flights.retarget(
        'card',
        toRect: destRect,
        ms: 300,
      );
      expect(flights.flightState('card'), const RetargetingFlight(ms: 300));
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        identical(
          beforeRectMoved.node,
          tester.widget<Moved>(find.byType(Moved)).node,
        ),
        isTrue,
      );

      for (var i = 0; i < 120 && flights.isFlying('card'); i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();
      await retargetRectFuture;
      expect(beforeRectMoved.node.pose['x'], closeTo(420, 1.0));
      expect(beforeRectMoved.node.pose['y'], closeTo(320, 1.0));
      expect(beforeRectMoved.node.pose['scaleX'], closeTo(2.0, 0.05));
      expect(find.byType(Moved), findsNothing);
    },
  );

  testWidgets(
    'checkScene reports zero jumps for explicit retarget(toTag) and retarget(toRect)',
    (tester) async {
      final tagReport = await checkScene(
        tester,
        () => const _ExplicitRetargetApp(),
        SceneScript.parse('''
{"steps": [
  {"tap": {"key": "open"}},
  {"wait": 120},
  {"tap": {"key": "retarget-tag"}},
  {"wait": 1400}
],
 "settle": 1000}'''),
      );
      expect(tagReport.errors, isEmpty, reason: '$tagReport');
      expect(tagReport.jumps, isEmpty, reason: '$tagReport');
      expect(find.byType(Moved), findsNothing);

      final rectReport = await checkScene(
        tester,
        () => const _ExplicitRetargetApp(),
        SceneScript.parse('''
{"steps": [
  {"tap": {"key": "open"}},
  {"wait": 120},
  {"tap": {"key": "retarget-rect"}},
  {"wait": 1400}
],
 "settle": 1000}'''),
      );
      expect(rectReport.errors, isEmpty, reason: '$rectReport');
      expect(rectReport.jumps, isEmpty, reason: '$rectReport');
      expect(find.byType(Moved), findsNothing);
    },
  );

  testWidgets('retarget snaps cleanly under reduced motion', (tester) async {
    final binding = tester.binding;
    FrameClock.debugNowOverride = () =>
        binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
    addTearDown(() => FrameClock.debugNowOverride = null);

    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _ExplicitRetargetApp(navigatorKey: navKey, reduced: true),
    );
    final flights = RouteFlight.of(navKey.currentContext!);

    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(Moved), findsOneWidget);

    final done = flights.retarget(
      'card',
      toRect: const Rect.fromLTWH(440, 340, 100, 100),
      ms: 400,
    );
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    await done;
    expect(find.byType(Moved), findsNothing);
    expect(flights.flightState('card'), isNull);
  });
}
