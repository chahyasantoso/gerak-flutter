import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

const _speed1xKey = ValueKey('gerak inspector speed 1x');
const _speed025xKey = ValueKey('gerak inspector speed 0.25x');
const _speed01xKey = ValueKey('gerak inspector speed 0.1x');
const _pickKey = ValueKey('gerak inspector pick');
const _pickerKey = ValueKey('gerak inspector picker');
const _freezeKey = ValueKey('gerak inspector freeze');
const _panelKey = ValueKey('gerak inspector panel');
const _closeKey = ValueKey('gerak inspector close');
const _scrubberTrackKey = ValueKey('gerak scrubber track');
const _scrubberButtonKey = ValueKey('gerak scrubber button');

Widget _wrap(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: SizedBox(width: 800, height: 600, child: child),
);

void main() {
  group('GerakInspector', () {
    late double savedDilation;

    setUp(() {
      savedDilation = timeDilation;
      timeDilation = 1.0;
    });

    tearDown(() {
      timeDilation = savedDilation;
    });

    group('validation and disabled mode', () {
      test('throws ArgumentError for invalid bufferMs values', () {
        for (final invalid in [
          0.0,
          -1.0,
          -3000.0,
          double.nan,
          double.infinity,
          double.negativeInfinity,
        ]) {
          expect(
            () => GerakInspector(
              bufferMs: invalid,
              child: const SizedBox.shrink(),
            ),
            throwsArgumentError,
            reason: 'Expected ArgumentError for bufferMs=$invalid',
          );
        }
      });

      testWidgets(
        'enabled: false renders child untouched with no toolbar and no timeDilation change',
        (tester) async {
          timeDilation = 2.5;
          try {
            await tester.pumpWidget(
              _wrap(
                GerakInspector(
                  enabled: false,
                  child: const Text('app-content'),
                ),
              ),
            );

            expect(find.text('app-content'), findsOneWidget);
            expect(find.byKey(_speed1xKey), findsNothing);
            expect(find.byKey(_pickKey), findsNothing);
            expect(find.byKey(_freezeKey), findsNothing);
            expect(find.byKey(_panelKey), findsNothing);
            expect(timeDilation, equals(2.5));
            expect(tester.takeException(), isNull);
          } finally {
            timeDilation = 1.0;
          }
        },
      );
    });

    group('slow motion', () {
      late ManualClock clock;
      late Engine<Object?> engine;

      setUp(() {
        clock = ManualClock();
        engine = createEngine<Object?>(clock: clock, writer: WidgetWriter());
      });

      tearDown(() {
        if (!engine.disposed) engine.dispose();
      });

      testWidgets(
        'toggles timeDilation across 1x, 0.25x, 0.1x and restores initial value on dispose',
        (tester) async {
          timeDilation = 2.0;
          try {
            await tester.pumpWidget(
              _wrap(
                GerakInspector(
                  engine: engine,
                  clock: clock,
                  enabled: true,
                  child: const SizedBox.expand(),
                ),
              ),
            );

            expect(timeDilation, equals(2.0));

            await tester.tap(find.byKey(_speed025xKey));
            await tester.pump();
            expect(timeDilation, equals(4.0));

            await tester.tap(find.byKey(_speed01xKey));
            await tester.pump();
            expect(timeDilation, equals(10.0));

            await tester.tap(find.byKey(_speed1xKey));
            await tester.pump();
            expect(timeDilation, equals(1.0));

            await tester.tap(find.byKey(_speed025xKey));
            await tester.pump();
            expect(timeDilation, equals(4.0));

            // Disposing restores the timeDilation captured when enabled.
            await tester.pumpWidget(const SizedBox.shrink());
            expect(timeDilation, equals(2.0));
          } finally {
            timeDilation = 1.0;
          }
        },
      );

      testWidgets('disabling restores initial timeDilation', (tester) async {
        timeDilation = 1.5;
        try {
          await tester.pumpWidget(
            _wrap(
              GerakInspector(
                engine: engine,
                clock: clock,
                enabled: true,
                child: const SizedBox.expand(),
              ),
            ),
          );

          await tester.tap(find.byKey(_speed01xKey));
          await tester.pump();
          expect(timeDilation, equals(10.0));

          await tester.pumpWidget(
            _wrap(
              GerakInspector(
                engine: engine,
                clock: clock,
                enabled: false,
                child: const SizedBox.expand(),
              ),
            ),
          );

          expect(timeDilation, equals(1.5));
          expect(find.byKey(_speed1xKey), findsNothing);
        } finally {
          timeDilation = 1.0;
        }
      });
    });

    group('tap-to-inspect', () {
      late ManualClock clock;
      late Engine<Object?> engine;
      late GerakNode boxNode;
      late GerakNode morphNode;

      setUp(() {
        clock = ManualClock();
        engine = createEngine<Object?>(clock: clock, writer: WidgetWriter());
        boxNode = GerakNode(name: 'hero-box');
        morphNode = GerakNode(name: 'morph-card');
      });

      tearDown(() {
        if (!engine.disposed) engine.dispose();
        boxNode.dispose();
        morphNode.dispose();
      });

      testWidgets(
        'picks a moving Moved widget, shows live diagnostics, and dismisses via close button',
        (tester) async {
          final element = engine.element(boxNode, const {'x': 0, 'y': 0});
          element.run(
            easeTo,
            EaseToParams(
              to: const {'x': 200, 'y': 0},
              ms: 1000,
              ease: Eases.linear,
            ),
          );

          await tester.pumpWidget(
            _wrap(
              GerakInspector(
                engine: engine,
                clock: clock,
                enabled: true,
                child: Stack(
                  children: [
                    Positioned(
                      left: 40,
                      top: 120,
                      child: Moved(
                        node: boxNode,
                        child: const SizedBox(width: 80, height: 80),
                      ),
                    ),
                    Positioned(
                      left: 40,
                      top: 260,
                      child: Moved.mirror(
                        node: boxNode,
                        child: const SizedBox(width: 80, height: 80),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

          // Advance halfway: boxNode is now drawn at left = 40 + 100 = 140..220.
          clock.step(500);
          await tester.pump(const Duration(milliseconds: 500));
          expect(boxNode.pose['x'], closeTo(100, 1e-3));

          // Enter pick mode.
          await tester.tap(find.byKey(_pickKey));
          await tester.pump();
          expect(find.byKey(_pickerKey), findsOneWidget);

          // Tap the moved box at its transformed on-screen center (180, 160).
          await tester.tapAt(const Offset(180, 160));
          await tester.pump();

          expect(find.byKey(_pickerKey), findsNothing);
          expect(find.byKey(_panelKey), findsOneWidget);

          // Verify node name, awake state, pose, speed, lane, and active run.
          final panel = find.byKey(_panelKey);
          expect(
            find.descendant(of: panel, matching: find.text('hero-box')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: panel, matching: find.text('awake')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: panel, matching: find.textContaining('x: 100')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: panel, matching: find.textContaining('/s')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: panel,
              matching: find.textContaining('main · replace'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: panel,
              matching: find.textContaining('main · easeTo · running'),
            ),
            findsOneWidget,
          );

          // Dismiss via close button.
          await tester.tap(find.byKey(_closeKey));
          await tester.pump();
          expect(find.byKey(_panelKey), findsNothing);

          // Tapping empty space closes pick mode cleanly without opening panel.
          await tester.tap(find.byKey(_pickKey));
          await tester.pump();
          await tester.tapAt(const Offset(750, 550));
          await tester.pump();
          expect(find.byKey(_pickerKey), findsNothing);
          expect(find.byKey(_panelKey), findsNothing);
        },
      );

      testWidgets('picks a MorphBox using its active morph bounds', (
        tester,
      ) async {
        final element = engine.element(morphNode, const {
          'width': 100,
          'height': 60,
          'radius': 12,
        });
        element.run(
          springTo,
          SpringToParams(to: const {'width': 140, 'height': 80}),
        );

        await tester.pumpWidget(
          _wrap(
            GerakInspector(
              engine: engine,
              clock: clock,
              enabled: true,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 40),
                  child: MorphBox(
                    node: morphNode,
                    maxSize: const Size(200, 120),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        );

        clock.step(50);
        await tester.pump(const Duration(milliseconds: 50));

        await tester.tap(find.byKey(_pickKey));
        await tester.pump();

        // Center of the MorphBox at (40 + 100, 300).
        await tester.tapAt(const Offset(140, 300));
        await tester.pump();

        final panel = find.byKey(_panelKey);
        expect(panel, findsOneWidget);
        expect(
          find.descendant(of: panel, matching: find.text('morph-card')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: panel, matching: find.textContaining('springTo')),
          findsOneWidget,
        );
      });
    });

    group('safe freeze-and-scrub', () {
      late ManualClock clock;
      late Engine<Object?> engine;
      late GerakNode mover;

      setUp(() {
        clock = ManualClock();
        engine = createEngine<Object?>(clock: clock, writer: WidgetWriter());
        mover = GerakNode(name: 'mover');
      });

      tearDown(() {
        if (!engine.disposed) engine.dispose();
        mover.dispose();
      });

      testWidgets(
        'freezes and scrubs safely without ReplayError when elements and values predate bufferMs',
        (tester) async {
          // Create element and value at t = 0, long before the 3000 ms buffer window.
          final progress = engine.value(0);
          final element = engine.element(mover, const {'x': 0});

          await tester.pumpWidget(
            _wrap(
              GerakInspector(
                engine: engine,
                clock: clock,
                enabled: true,
                bufferMs: 3000,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Moved(
                    node: mover,
                    child: const SizedBox(width: 40, height: 40),
                  ),
                ),
              ),
            ),
          );

          // Advance past 4000 ms while mover rests at x = 0.
          for (var i = 0; i < 40; i += 1) {
            clock.step(100);
            progress.set(i / 40);
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(clock.now(), equals(4000));
          expect(mover.pose['x'], closeTo(0, 1e-3));

          // Start a 3000 ms linear move during [4000, 7000] so at t = 6000 it is at x = 200
          // and still active after resume.
          element.run(
            easeTo,
            EaseToParams(to: const {'x': 300}, ms: 3000, ease: Eases.linear),
          );

          for (var i = 0; i < 20; i += 1) {
            clock.step(100);
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(clock.now(), equals(6000));
          expect(mover.pose['x'], closeTo(200, 1e-2));

          // Tap Freeze: must freeze engine, render Scrubber, and throw zero ReplayError.
          await tester.tap(find.byKey(_freezeKey));
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(engine.debugFrozen, isTrue);
          expect(find.byType(Scrubber), findsOneWidget);
          expect(find.text('Resume'), findsOneWidget);

          // Scrub backward to 0 ms (left edge of track, inset by 6 px thumb radius).
          final trackRect = tester.getRect(find.byKey(_scrubberTrackKey));
          await tester.tapAt(Offset(trackRect.left + 6, trackRect.center.dy));
          await tester.pump();

          expect(mover.pose['x'], closeTo(0, 1e-2));

          // Engine ticks remain suppressed while frozen.
          clock.step(200);
          await tester.pump(const Duration(milliseconds: 200));
          expect(mover.pose['x'], closeTo(0, 1e-2));

          // Play from scrubber advances playback along the frozen timeline.
          await tester.tap(find.byKey(_scrubberButtonKey));
          await tester.pump();
          clock.step(2000);
          await tester.pump();
          expect(mover.pose['x']!, greaterThan(50));

          // Tap Resume: unfreezes engine, dismisses Scrubber, restores live motion cleanly.
          await tester.tap(find.byKey(_freezeKey));
          await tester.pump();

          expect(engine.debugFrozen, isFalse);
          expect(find.byType(Scrubber), findsNothing);
          expect(find.text('Freeze'), findsOneWidget);

          // Advance live clock so the active run continues to its destination (300).
          clock.step(1000);
          await tester.pump(const Duration(milliseconds: 1000));
          expect(mover.pose['x'], closeTo(300, 1e-2));
          expect(tester.takeException(), isNull);
        },
      );
    });

    group('GerakStageScope and lifecycle', () {
      testWidgets('resolves engine from GerakStageScope by default', (
        tester,
      ) async {
        final clock = ManualClock();
        final stage = GerakStage(clock: clock);
        addTearDown(stage.dispose);

        final node = stage.node('scoped');
        stage.engine.element(node, const {'x': 10});

        await tester.pumpWidget(
          _wrap(
            GerakStageScope(
              stage: stage,
              child: GerakInspector(
                clock: clock,
                enabled: true,
                child: Moved(
                  node: node,
                  child: const SizedBox(width: 24, height: 24),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(_freezeKey));
        await tester.pump();

        expect(stage.engine.debugFrozen, isTrue);
        expect(find.byType(Scrubber), findsOneWidget);
      });

      testWidgets(
        'clearing engine to null rebinds to GerakStageScope and enable resolves scope',
        (tester) async {
          final clock = ManualClock();
          final stage = GerakStage(clock: clock);
          final explicitEngine = createEngine<Object?>(
            clock: clock,
            writer: WidgetWriter(),
          );
          final node = stage.node('scoped', rest: const {'x': 0});
          addTearDown(() {
            if (!explicitEngine.disposed) explicitEngine.dispose();
            stage.dispose();
          });
          stage.engine.element(node, const {'x': 0});

          // Start enabled with an explicit engine, then clear engine to null.
          await tester.pumpWidget(
            _wrap(
              GerakStageScope(
                stage: stage,
                child: GerakInspector(
                  engine: explicitEngine,
                  clock: clock,
                  enabled: true,
                  child: Moved(
                    node: node,
                    child: const SizedBox(width: 24, height: 24),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpWidget(
            _wrap(
              GerakStageScope(
                stage: stage,
                child: GerakInspector(
                  clock: clock,
                  enabled: true,
                  child: Moved(
                    node: node,
                    child: const SizedBox(width: 24, height: 24),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.byKey(_freezeKey));
          await tester.pump();
          expect(stage.engine.debugFrozen, isTrue);
          expect(explicitEngine.debugFrozen, isFalse);

          // Resume, unmount, then start disabled with engine: null and enable.
          await tester.tap(find.byKey(_freezeKey));
          await tester.pump();
          expect(stage.engine.debugFrozen, isFalse);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(
            _wrap(
              GerakStageScope(
                stage: stage,
                child: GerakInspector(
                  clock: clock,
                  enabled: false,
                  child: const SizedBox(width: 24, height: 24),
                ),
              ),
            ),
          );
          expect(find.byKey(_freezeKey), findsNothing);

          await tester.pumpWidget(
            _wrap(
              GerakStageScope(
                stage: stage,
                child: GerakInspector(
                  clock: clock,
                  enabled: true,
                  child: const SizedBox(width: 24, height: 24),
                ),
              ),
            ),
          );
          await tester.tap(find.byKey(_freezeKey));
          await tester.pump();
          expect(stage.engine.debugFrozen, isTrue);
        },
      );

      testWidgets(
        'throws FlutterError when enabled without engine or GerakStageScope and disposes cleanly',
        (tester) async {
          await tester.pumpWidget(
            _wrap(
              GerakInspector(enabled: true, child: const SizedBox.shrink()),
            ),
          );

          final error = tester.takeException();
          expect(
            error,
            isA<FlutterError>().having(
              (e) => e.message,
              'message',
              equals(
                'GerakStageScope.of: no GerakStageScope above this context',
              ),
            ),
          );

          // Unmounting after failed initialization must not throw LateInitializationError.
          await tester.pumpWidget(const SizedBox.shrink());
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'disposing while frozen unfreezes engine, restores timeDilation, and stops owned clock',
        (tester) async {
          timeDilation = 1.25;
          final clock = ManualClock();
          final engine = createEngine<Object?>(
            clock: clock,
            writer: WidgetWriter(),
          );
          final node = GerakNode(name: 'box');
          addTearDown(() {
            if (!engine.disposed) engine.dispose();
            node.dispose();
          });

          try {
            engine.element(node, const {'x': 42});

            await tester.pumpWidget(
              _wrap(
                GerakInspector(
                  engine: engine,
                  // Omit clock so GerakInspector owns an internal FrameClock.
                  enabled: true,
                  child: Moved(
                    node: node,
                    child: const SizedBox(width: 40, height: 40),
                  ),
                ),
              ),
            );

            await tester.tap(find.byKey(_speed025xKey));
            await tester.pump();
            expect(timeDilation, equals(4.0));

            await tester.tap(find.byKey(_freezeKey));
            await tester.pump();
            expect(engine.debugFrozen, isTrue);

            // Start playing on the owned FrameClock before unmounting while frozen.
            await tester.tap(find.byKey(_scrubberButtonKey));
            await tester.pump();

            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(milliseconds: 50));

            expect(engine.debugFrozen, isFalse);
            expect(timeDilation, equals(1.25));
            expect(node.pose['x'], closeTo(42, 1e-6));
            expect(tester.takeException(), isNull);
          } finally {
            timeDilation = 1.0;
          }
        },
      );
    });

    group('discriminated unions', () {
      test('exhaustive switch over InspectorPlayback and InspectorSpeed', () {
        String describePlayback(InspectorPlayback playback) =>
            switch (playback) {
              LivePlayback() => 'live',
              FrozenPlayback(:final durationMs, :final cursorMs) =>
                'frozen:$cursorMs/$durationMs',
            };

        String describeSpeed(InspectorSpeed speed) => switch (speed) {
          InspectorSpeed.x1 => '${speed.label}@${speed.timeDilation}',
          InspectorSpeed.x025 => '${speed.label}@${speed.timeDilation}',
          InspectorSpeed.x01 => '${speed.label}@${speed.timeDilation}',
        };

        expect(describePlayback(const LivePlayback()), equals('live'));
        expect(
          describePlayback(
            const FrozenPlayback(durationMs: 3000, cursorMs: 1200),
          ),
          equals('frozen:1200.0/3000.0'),
        );
        expect(const LivePlayback(), equals(const LivePlayback()));
        expect(
          const FrozenPlayback(durationMs: 3000, cursorMs: 1200),
          equals(const FrozenPlayback(durationMs: 3000, cursorMs: 1200)),
        );

        expect([
          for (final s in InspectorSpeed.values) describeSpeed(s),
        ], equals(['1×@1.0', '0.25×@4.0', '0.1×@10.0']));
      });
    });
  });
}
