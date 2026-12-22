import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart' show EaseToParams, easeTo;
import 'package:gerak_flutter/gerak_flutter.dart';

Widget _host(Widget child) => MediaQuery(
  data: const MediaQueryData(),
  child: Directionality(textDirection: TextDirection.ltr, child: child),
);

FrameTiming _timing({
  required int vsyncStartUs,
  required int buildUs,
  required int rasterUs,
}) {
  final buildStart = vsyncStartUs;
  final buildFinish = buildStart + buildUs;
  final rasterStart = buildFinish;
  final rasterFinish = rasterStart + rasterUs;
  return FrameTiming(
    vsyncStart: vsyncStartUs,
    buildStart: buildStart,
    buildFinish: buildFinish,
    rasterStart: rasterStart,
    rasterFinish: rasterFinish,
    rasterFinishWallTime: rasterFinish,
  );
}

void main() {
  group(GerakPerfOverlay, () {
    late ManualClock clock;
    late Engine<Object?> engine;

    setUp(() {
      clock = ManualClock(0);
      engine = createEngine<Object?>(clock: clock, writer: WidgetWriter());
    });

    tearDown(() {
      if (!engine.disposed) {
        engine.dispose();
      }
    });

    testWidgets('renders engine.stats() awake/total/runs/writes counts', (
      tester,
    ) async {
      final node = GerakNode(name: 'box');
      addTearDown(node.dispose);
      final element = engine.element(node, const {'x': 0});
      element.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));
      clock.step(16);

      await tester.pumpWidget(
        _host(GerakPerfOverlay(engine: engine, child: const SizedBox.expand())),
      );

      expect(find.textContaining('awake 1/1'), findsOneWidget);
      expect(find.textContaining('runs 1'), findsOneWidget);
      expect(find.textContaining('writes 1'), findsOneWidget);
    });

    testWidgets('updates on engine ticks and simulated FrameTiming callbacks', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(GerakPerfOverlay(engine: engine, child: const SizedBox.expand())),
      );

      expect(find.textContaining('-- fps'), findsOneWidget);
      expect(find.textContaining('awake 0/0'), findsOneWidget);

      // Start a run and step the engine clock.
      final node = GerakNode(name: 'card');
      addTearDown(node.dispose);
      final element = engine.element(node, const {'x': 0});
      element.run(easeTo, const EaseToParams(to: {'x': 50}, ms: 100));
      clock.step(16);
      await tester.pump();

      expect(find.textContaining('awake 1/1'), findsOneWidget);
      expect(find.textContaining('runs 1'), findsOneWidget);
      expect(find.textContaining('writes 1'), findsOneWidget);

      // Simulate 3 frames at 60Hz (16667us apart) with known UI/GPU peaks.
      tester.binding.platformDispatcher.onReportTimings?.call([
        _timing(vsyncStartUs: 0, buildUs: 2000, rasterUs: 3000),
        _timing(vsyncStartUs: 16667, buildUs: 4500, rasterUs: 6200),
        _timing(vsyncStartUs: 33334, buildUs: 1500, rasterUs: 2500),
      ]);
      await tester.pump();

      expect(find.textContaining('60 fps'), findsOneWidget);
      expect(find.textContaining('ui 4.5ms'), findsOneWidget);
      expect(find.textContaining('gpu 6.2ms'), findsOneWidget);

      // Finish the run and report another frame; stats reflect settled state.
      clock.step(200);
      tester.binding.platformDispatcher.onReportTimings?.call([
        _timing(vsyncStartUs: 50001, buildUs: 1000, rasterUs: 1200),
      ]);
      await tester.pump();

      expect(find.textContaining('awake 0/1'), findsOneWidget);
      expect(find.textContaining('runs 0'), findsOneWidget);
    });

    testWidgets(
      'returns child directly with zero overlay when enabled: false',
      (tester) async {
        await tester.pumpWidget(
          _host(
            GerakPerfOverlay(
              engine: engine,
              enabled: false,
              child: const Text('content'),
            ),
          ),
        );

        expect(find.text('content'), findsOneWidget);
        expect(find.textContaining('awake'), findsNothing);
        expect(find.byType(Stack), findsNothing);
      },
    );

    testWidgets('resolves engine from GerakStageScope', (tester) async {
      final stageClock = ManualClock(0);
      final stage = GerakStage(clock: stageClock);
      addTearDown(stage.dispose);

      final node = stage.node('pill');
      stage.engine.element(node, const {'opacity': 1});
      stageClock.step(16);

      await tester.pumpWidget(
        _host(
          GerakStageScope(
            stage: stage,
            child: const GerakPerfOverlay(child: SizedBox.expand()),
          ),
        ),
      );

      expect(find.textContaining('awake 0/1'), findsOneWidget);
      expect(find.textContaining('runs 0'), findsOneWidget);
    });

    testWidgets(
      'missing GerakStageScope throws FlutterError without LateInitializationError',
      (tester) async {
        await tester.pumpWidget(
          _host(const GerakPerfOverlay(child: SizedBox.expand())),
        );

        final error = tester.takeException();
        expect(error, isA<FlutterError>());
        expect(error.toString(), contains('GerakStageScope'));

        await tester.pumpWidget(_host(const SizedBox.shrink()));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'does not intercept taps and excludes overlay text from semantics',
      (tester) async {
        var taps = 0;
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _host(
              GerakPerfOverlay(
                engine: engine,
                alignment: Alignment.topLeft,
                padding: EdgeInsets.zero,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps += 1,
                  child: const Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: 240,
                      height: 80,
                      child: Text('underlying'),
                    ),
                  ),
                ),
              ),
            ),
          );

          // Tap directly on the top-left corner where the overlay pill sits.
          await tester.tapAt(const Offset(20, 12));
          await tester.pump();
          expect(taps, 1);

          // Underlying child is in the semantics tree; overlay text is excluded.
          expect(find.semantics.byLabel('underlying'), findsOne);
          expect(find.semantics.byLabel(RegExp('awake')), findsNothing);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets('cleans up timings callback on disable and dispose', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          GerakPerfOverlay(
            engine: engine,
            enabled: true,
            child: const SizedBox.expand(),
          ),
        ),
      );

      tester.binding.platformDispatcher.onReportTimings?.call([
        _timing(vsyncStartUs: 0, buildUs: 5000, rasterUs: 7000),
        _timing(vsyncStartUs: 16667, buildUs: 5000, rasterUs: 7000),
      ]);
      await tester.pump();
      expect(find.textContaining('ui 5.0ms'), findsOneWidget);

      // Disable: timings callback removed and rolling window cleared.
      await tester.pumpWidget(
        _host(
          GerakPerfOverlay(
            engine: engine,
            enabled: false,
            child: const SizedBox.expand(),
          ),
        ),
      );

      // Firing timings while disabled must not record samples or throw.
      tester.binding.platformDispatcher.onReportTimings?.call([
        _timing(vsyncStartUs: 33334, buildUs: 9900, rasterUs: 9900),
        _timing(vsyncStartUs: 50001, buildUs: 9900, rasterUs: 9900),
      ]);
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Re-enabling starts from a clean window (not the 9.9ms frames).
      await tester.pumpWidget(
        _host(
          GerakPerfOverlay(
            engine: engine,
            enabled: true,
            child: const SizedBox.expand(),
          ),
        ),
      );
      expect(find.textContaining('-- fps'), findsOneWidget);
      expect(find.textContaining('ui 0.0ms'), findsOneWidget);

      // Dispose: timings callback removed cleanly.
      await tester.pumpWidget(_host(const SizedBox.shrink()));
      tester.binding.platformDispatcher.onReportTimings?.call([
        _timing(vsyncStartUs: 66668, buildUs: 3000, rasterUs: 3000),
      ]);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'skips GerakStageScope lookup when disabled and resolves on enable',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const GerakPerfOverlay(
              enabled: false,
              child: Text('standalone', textDirection: TextDirection.ltr),
            ),
          ),
        );
        expect(find.text('standalone'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final stage = GerakStage(clock: clock);
        addTearDown(stage.dispose);
        final node = stage.node('card', rest: const {'x': 0});
        stage.engine.element(node, const {'x': 0});

        await tester.pumpWidget(
          _host(
            GerakStageScope(
              stage: stage,
              child: const GerakPerfOverlay(
                enabled: false,
                child: SizedBox.expand(),
              ),
            ),
          ),
        );
        expect(find.textContaining('awake'), findsNothing);

        await tester.pumpWidget(
          _host(
            GerakStageScope(
              stage: stage,
              child: const GerakPerfOverlay(
                enabled: true,
                child: SizedBox.expand(),
              ),
            ),
          ),
        );
        expect(find.textContaining('awake 1/1'), findsOneWidget);
      },
    );
  });
}
