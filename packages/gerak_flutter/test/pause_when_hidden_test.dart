import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/pause_when_hidden.dart';

void main() {
  group('PauseWhenHidden', () {
    late ManualClock clock;
    late Engine<GerakNode> engine;

    setUp(() {
      clock = ManualClock();
      engine = createEngine(clock: clock, writer: WidgetWriter());
    });

    tearDown(() {
      engine.dispose();
    });

    test('validates constructor arguments with ArgumentError', () {
      final time = engine.pausableTime();

      expect(
        () => PauseWhenHidden(child: const SizedBox.shrink()),
        throwsArgumentError,
      );
      expect(
        () => PauseWhenHidden(
          time: time,
          times: [time],
          child: const SizedBox.shrink(),
        ),
        throwsArgumentError,
      );
      expect(
        () => PauseWhenHidden(
          time: time,
          minVisibleFraction: 0,
          child: const SizedBox.shrink(),
        ),
        throwsArgumentError,
      );
      expect(
        () => PauseWhenHidden(
          time: time,
          minVisibleFraction: -0.1,
          child: const SizedBox.shrink(),
        ),
        throwsArgumentError,
      );
      expect(
        () => PauseWhenHidden(
          time: time,
          minVisibleFraction: 1.01,
          child: const SizedBox.shrink(),
        ),
        throwsArgumentError,
      );
      expect(
        () => PauseWhenHidden(
          time: time,
          minVisibleFraction: double.nan,
          child: const SizedBox.shrink(),
        ),
        throwsArgumentError,
      );
      expect(
        () => PauseWhenHidden(
          time: time,
          minVisibleFraction: double.infinity,
          child: const SizedBox.shrink(),
        ),
        throwsArgumentError,
      );

      expect(
        PauseWhenHidden(
          time: time,
          minVisibleFraction: 1,
          child: const SizedBox.shrink(),
        ),
        isA<PauseWhenHidden>(),
      );
      expect(
        PauseWhenHidden(times: [time], child: const SizedBox.shrink()),
        isA<PauseWhenHidden>(),
      );
    });

    testWidgets(
      'pauses when TickerMode is disabled and resumes when re-enabled',
      (tester) async {
        final time = engine.pausableTime();

        Widget buildTree({required bool enabled}) => TickerMode(
          enabled: enabled,
          child: PauseWhenHidden(time: time, child: const SizedBox.shrink()),
        );

        await tester.pumpWidget(buildTree(enabled: true));
        expect(time.running, isTrue);
        clock.step(20);
        expect(time.current, 20);

        await tester.pumpWidget(buildTree(enabled: false));
        expect(time.running, isFalse);
        clock.step(80);
        expect(time.current, 20);

        await tester.pumpWidget(buildTree(enabled: true));
        expect(time.running, isTrue);
        clock.step(30);
        expect(time.current, 50);
      },
    );

    testWidgets(
      'pauses when covered by a non-opaque GerakPageRoute and resumes on pop',
      (tester) async {
        final time = engine.pausableTime();
        final navigatorKey = GlobalKey<NavigatorState>();

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Navigator(
              key: navigatorKey,
              onGenerateRoute: (_) => GerakPageRoute<void>(
                opaque: true,
                builder: (_) =>
                    PauseWhenHidden(time: time, child: const SizedBox.expand()),
              ),
            ),
          ),
        );

        expect(time.running, isTrue);

        navigatorKey.currentState!.push<void>(
          GerakPageRoute<void>(
            opaque: false,
            transitionDuration: const Duration(milliseconds: 200),
            reverseTransitionDuration: const Duration(milliseconds: 200),
            builder: (_) => const SizedBox.expand(),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(time.running, isTrue);

        await tester.pumpAndSettle();
        expect(time.running, isFalse);

        navigatorKey.currentState!.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(time.running, isTrue);

        await tester.pumpAndSettle();
        expect(time.running, isTrue);
      },
    );

    testWidgets(
      'pauses when scrolled below 1% visible in ListView and resumes when scrolled back',
      (tester) async {
        final time = engine.pausableTime();
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 200,
                height: 200,
                child: ListView(
                  controller: controller,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
                  children: [
                    PauseWhenHidden(
                      time: time,
                      child: const SizedBox(width: 200, height: 100),
                    ),
                    const SizedBox(width: 200, height: 800),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(time.running, isTrue);

        // 2 px visible out of 100 px = 2% >= 1% -> still running.
        controller.jumpTo(98);
        await tester.pump();
        expect(time.running, isTrue);

        // 0.5 px visible out of 100 px = 0.5% < 1% -> paused.
        controller.jumpTo(99.5);
        await tester.pump();
        expect(time.running, isFalse);

        // Completely off-screen -> remains paused.
        controller.jumpTo(200);
        await tester.pump();
        expect(time.running, isFalse);

        // Scroll back into view -> resumes.
        controller.jumpTo(0);
        await tester.pump();
        expect(time.running, isTrue);
      },
    );

    testWidgets('respects custom minVisibleFraction in ListView', (
      tester,
    ) async {
      final time = engine.pausableTime();
      final controller = ScrollController();
      addTearDown(controller.dispose);

      Widget buildList(double minVisibleFraction) => Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 200,
            height: 200,
            child: ListView(
              controller: controller,
              scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
              children: [
                PauseWhenHidden(
                  time: time,
                  minVisibleFraction: minVisibleFraction,
                  child: const SizedBox(width: 200, height: 100),
                ),
                const SizedBox(width: 200, height: 800),
              ],
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildList(0.5));
      expect(time.running, isTrue);

      // 50% visible -> still running.
      controller.jumpTo(50);
      await tester.pump();
      expect(time.running, isTrue);

      // 49% visible < 50% -> paused.
      controller.jumpTo(51);
      await tester.pump();
      expect(time.running, isFalse);

      // Lower threshold to 0.4 at same scroll offset -> resumes.
      await tester.pumpWidget(buildList(0.4));
      expect(time.running, isTrue);
    });

    testWidgets(
      'pauses on background AppLifecycleStates and resumes on resumed',
      (tester) async {
        addTearDown(
          () => tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          ),
        );
        final time = engine.pausableTime();

        await tester.pumpWidget(
          PauseWhenHidden(time: time, child: const SizedBox.shrink()),
        );
        expect(time.running, isTrue);

        for (final state in const [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.detached,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
          expect(time.running, isFalse, reason: 'Expected pause for $state');

          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          expect(time.running, isTrue, reason: 'Expected resume after $state');
        }
      },
    );

    testWidgets(
      'stays paused across overlapping hide reasons until all clear',
      (tester) async {
        addTearDown(
          () => tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          ),
        );
        final time = engine.pausableTime();
        final controller = ScrollController();
        addTearDown(controller.dispose);

        Widget buildTree({required bool tickerEnabled}) => Directionality(
          textDirection: TextDirection.ltr,
          child: TickerMode(
            enabled: tickerEnabled,
            child: Center(
              child: SizedBox(
                width: 200,
                height: 200,
                child: ListView(
                  controller: controller,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
                  children: [
                    PauseWhenHidden(
                      time: time,
                      child: const SizedBox(width: 200, height: 100),
                    ),
                    const SizedBox(width: 200, height: 800),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.pumpWidget(buildTree(tickerEnabled: true));
        expect(time.running, isTrue);

        // Activate TickerMode off, scrolled out, and app backgrounded together.
        await tester.pumpWidget(buildTree(tickerEnabled: false));
        controller.jumpTo(200);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        expect(time.running, isFalse);

        // Clear app backgrounded: still paused (TickerMode + scrolledOut).
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        expect(time.running, isFalse);

        // Clear TickerMode off: still paused (scrolledOut).
        await tester.pumpWidget(buildTree(tickerEnabled: true));
        expect(time.running, isFalse);

        // Clear scrolledOut: all reasons cleared, now resumes.
        controller.jumpTo(0);
        await tester.pump();
        expect(time.running, isTrue);
      },
    );

    testWidgets(
      'preserves app-paused PausableTime across hide and show transitions',
      (tester) async {
        final runningTime = engine.pausableTime();
        final appPausedTime = engine.pausableTime()..pause();

        Widget buildTree({required bool enabled}) => TickerMode(
          enabled: enabled,
          child: PauseWhenHidden(
            times: [runningTime, appPausedTime],
            child: const SizedBox.shrink(),
          ),
        );

        await tester.pumpWidget(buildTree(enabled: true));
        expect(runningTime.running, isTrue);
        expect(appPausedTime.running, isFalse);

        await tester.pumpWidget(buildTree(enabled: false));
        expect(runningTime.running, isFalse);
        expect(appPausedTime.running, isFalse);

        await tester.pumpWidget(buildTree(enabled: true));
        expect(runningTime.running, isTrue);
        expect(appPausedTime.running, isFalse);
      },
    );

    testWidgets(
      'swapping time and times on didUpdateWidget releases removed paused times and pauses newly added running times',
      (tester) async {
        final removedWidgetPaused = engine.pausableTime();
        final keptWidgetPaused = engine.pausableTime();
        final removedAppPaused = engine.pausableTime()..pause();

        await tester.pumpWidget(
          TickerMode(
            enabled: false,
            child: PauseWhenHidden(
              times: [removedWidgetPaused, keptWidgetPaused, removedAppPaused],
              child: const SizedBox.shrink(),
            ),
          ),
        );

        expect(removedWidgetPaused.running, isFalse);
        expect(keptWidgetPaused.running, isFalse);
        expect(removedAppPaused.running, isFalse);

        final addedRunning = engine.pausableTime();
        final addedAppPaused = engine.pausableTime()..pause();

        await tester.pumpWidget(
          TickerMode(
            enabled: false,
            child: PauseWhenHidden(
              times: [keptWidgetPaused, addedRunning, addedAppPaused],
              child: const SizedBox.shrink(),
            ),
          ),
        );

        expect(removedWidgetPaused.running, isTrue);
        expect(removedAppPaused.running, isFalse);
        expect(keptWidgetPaused.running, isFalse);
        expect(addedRunning.running, isFalse);
        expect(addedAppPaused.running, isFalse);

        // Swap from `times` to single `time` while still hidden.
        final singleAdded = engine.pausableTime();
        await tester.pumpWidget(
          TickerMode(
            enabled: false,
            child: PauseWhenHidden(
              time: singleAdded,
              child: const SizedBox.shrink(),
            ),
          ),
        );

        expect(keptWidgetPaused.running, isTrue);
        expect(addedRunning.running, isTrue);
        expect(addedAppPaused.running, isFalse);
        expect(singleAdded.running, isFalse);

        await tester.pumpWidget(
          TickerMode(
            enabled: true,
            child: PauseWhenHidden(
              time: singleAdded,
              child: const SizedBox.shrink(),
            ),
          ),
        );

        expect(singleAdded.running, isTrue);
      },
    );

    testWidgets(
      'dispose removes listeners and resumes widget-paused times without resuming app-paused times',
      (tester) async {
        addTearDown(
          () => tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          ),
        );
        final widgetPaused = engine.pausableTime();
        final appPaused = engine.pausableTime()..pause();
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TickerMode(
              enabled: false,
              child: SizedBox(
                width: 200,
                height: 200,
                child: ListView(
                  controller: controller,
                  children: [
                    PauseWhenHidden(
                      times: [widgetPaused, appPaused],
                      child: const SizedBox(width: 200, height: 100),
                    ),
                    const SizedBox(width: 200, height: 800),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(widgetPaused.running, isFalse);
        expect(appPaused.running, isFalse);

        // Dispose PauseWhenHidden while ListView remains mounted.
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 200,
              height: 200,
              child: ListView(
                controller: controller,
                children: const [SizedBox(width: 200, height: 900)],
              ),
            ),
          ),
        );

        expect(widgetPaused.running, isTrue);
        expect(appPaused.running, isFalse);

        // Firing scroll and lifecycle notifications after dispose does not
        // pause the previously bound time or throw.
        controller.jumpTo(300);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        expect(widgetPaused.running, isTrue);
        expect(appPaused.running, isFalse);
      },
    );
  });
}
