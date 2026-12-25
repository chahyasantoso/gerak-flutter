import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

class _CustomStage extends GerakStage {
  _CustomStage({super.policy});
}

void main() {
  group(GerakStage, () {
    group('defaults', () {
      late GerakStage stage;

      setUp(() {
        stage = GerakStage();
      });

      tearDown(() {
        stage.dispose();
      });

      test('creates an owned $FrameClock, $WidgetWriter, and $Engine', () {
        expect(stage.clock, isA<FrameClock>());
        expect(stage.engine, isA<Engine<Object?>>());
        expect(stage.disposed, isFalse);
        expect(stage.policy, equals(MotionPolicy.full));

        final node = stage.node('card');
        stage.engine.element(node, const {'x': 12});
        expect(node.pose['x'], equals(12));
      });

      test('supports subclassing', () {
        final custom = _CustomStage(policy: MotionPolicy.reduced);
        addTearDown(custom.dispose);

        expect(custom, isA<GerakStage>());
        expect(custom.policy, equals(MotionPolicy.reduced));
      });
    });

    group('history', () {
      testWidgets('shows the past of its nodes again and goes on from it', (
        tester,
      ) async {
        final clock = ManualClock();
        final stage = GerakStage(clock: clock, history: 1000);
        addTearDown(stage.dispose);
        final removed = <GerakNode>[];
        final node = GerakNode(name: 'box', onRemoved: removed.add);
        const box = SizedBox.square(key: Key('box'), dimension: 10);
        await tester.pumpWidget(
          Align(
            alignment: Alignment.topLeft,
            child: Moved(node: node, child: box),
          ),
        );
        double left() => tester.getTopLeft(find.byKey(const Key('box'))).dx;

        final element = stage.engine.element(node, const {'x': 0});
        clock.to(100);
        element.run(springTo, const SpringToParams(to: {'x': 300}));
        clock.to(200);
        await tester.pump();
        final then = left();
        expect(then, greaterThan(0));
        clock.to(500);
        element.remove();
        clock.to(600);
        await tester.pump();
        expect(node.state, NodeState.kept);
        expect(removed, isEmpty);

        stage.engine.rewindTo(200);
        await tester.pump();
        expect(node.state, NodeState.placed);
        expect(left(), closeTo(then, 1e-6));
        stage.engine.resume();
        clock.to(700);
        await tester.pump();
        expect(left(), greaterThan(then));

        element.remove();
        clock
          ..to(800)
          ..to(1700);
        expect(removed, isEmpty);
        clock
          ..to(1900)
          ..to(1920);
        expect(removed, [node]);
      });

      test('is off unless asked for', () {
        final stage = GerakStage(clock: ManualClock());
        addTearDown(stage.dispose);
        expect(() => stage.engine.rewindTo(0), throwsStateError);
      });
    });

    group('node', () {
      late GerakStage stage;

      setUp(() {
        stage = GerakStage(clock: ManualClock());
      });

      tearDown(() {
        stage.dispose();
      });

      test('caches $GerakNode identically across calls for the same name', () {
        final first = stage.node('hero', rest: const {'opacity': 0});
        final second = stage.node('hero', rest: const {'opacity': 1});
        final other = stage.node('badge');

        expect(identical(first, second), isTrue);
        expect(identical(first, other), isFalse);
        expect(first.name, equals('hero'));
        expect(first.pose, equals(const {'opacity': 0}));
      });

      test('throws $StateError after stage is disposed', () {
        stage.dispose();

        expect(
          () => stage.node('hero'),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              equals('GerakStage: stage is disposed'),
            ),
          ),
        );
      });
    });

    group('pausable', () {
      late ManualClock clock;
      late GerakStage stage;

      setUp(() {
        clock = ManualClock();
        stage = GerakStage(clock: clock);
      });

      tearDown(() {
        stage.dispose();
      });

      test(
        'caches $PausableTime identically across calls for the same name',
        () {
          final first = stage.pausable('ambient', running: false);
          final second = stage.pausable('ambient', running: true);
          final other = stage.pausable('timeline');

          expect(identical(first, second), isTrue);
          expect(identical(first, other), isFalse);
          expect(first.running, isFalse);
          expect(other.running, isTrue);
        },
      );

      test('throws $StateError after stage is disposed', () {
        stage.dispose();

        expect(
          () => stage.pausable('ambient'),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              equals('GerakStage: stage is disposed'),
            ),
          ),
        );
      });
    });

    group('policy', () {
      test('applies initial $MotionPolicy and updates it live on $Engine', () {
        final stage = GerakStage(
          clock: ManualClock(),
          policy: MotionPolicy.reduced,
        );
        addTearDown(stage.dispose);

        expect(stage.policy, equals(MotionPolicy.reduced));
        expect(stage.engine.policy, equals(MotionPolicy.reduced));

        stage.policy = MotionPolicy.full;

        expect(stage.policy, equals(MotionPolicy.full));
        expect(stage.engine.policy, equals(MotionPolicy.full));
      });
    });

    group('injected clock and writer', () {
      test('does not stop an externally injected $FrameClock on dispose', () {
        final externalClock = FrameClock();
        addTearDown(externalClock.stop);
        final stage = GerakStage(clock: externalClock);

        stage.dispose();

        expect(externalClock.stopped, isFalse);
      });

      test('routes writes through a custom $Writer such as routeWriters', () {
        final clock = ManualClock();
        final widgets = WidgetWriter();
        final custom = CollectingWriter<String>(clock);
        final stage = GerakStage(
          clock: clock,
          writer: routeWriters(widgets, custom),
        );
        addTearDown(stage.dispose);

        final widgetNode = stage.node('panel');
        stage.engine.element(widgetNode, const {'x': 24});
        stage.engine.element('canvas-item', const {'y': 48});

        expect(widgetNode.pose['x'], equals(24));
        expect(custom.writes.single.pose['y'], equals(48));
      });
    });

    group('dispose', () {
      test('stops owned $FrameClock, disposes $Engine and cached $GerakNode s, '
          'and is idempotent', () {
        final stage = GerakStage();
        final ownedClock = stage.clock as FrameClock;
        final node = stage.node('box');
        stage.pausable('loop');

        stage.dispose();

        expect(stage.disposed, isTrue);
        expect(stage.engine.disposed, isTrue);
        expect(ownedClock.stopped, isTrue);
        expect(() => node.addListener(() {}), throwsFlutterError);

        // Calling dispose again is a no-op.
        expect(stage.dispose, returnsNormally);
      });

      test('is safe when $Engine was already disposed beforehand', () {
        final stage = GerakStage(clock: ManualClock());
        final node = stage.node('box');

        stage.engine.dispose();
        expect(stage.dispose, returnsNormally);

        expect(stage.disposed, isTrue);
        expect(() => node.addListener(() {}), throwsFlutterError);
      });

      test('is safe when $Writer was already disposed beforehand', () {
        final writer = WidgetWriter();
        final stage = GerakStage(clock: ManualClock(), writer: writer);
        final node = stage.node('box');

        writer.dispose();
        expect(stage.dispose, returnsNormally);

        expect(stage.disposed, isTrue);
        expect(stage.engine.disposed, isTrue);
        expect(() => node.addListener(() {}), throwsFlutterError);
      });
    });
  });

  group(GerakStageScope, () {
    group('of', () {
      testWidgets('returns nearest $GerakStage above context', (tester) async {
        final stage = GerakStage(clock: ManualClock());
        addTearDown(stage.dispose);
        GerakStage? resolved;

        await tester.pumpWidget(
          GerakStageScope(
            stage: stage,
            child: Builder(
              builder: (context) {
                resolved = GerakStageScope.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(identical(resolved, stage), isTrue);
      });

      testWidgets('throws $FlutterError when no $GerakStageScope is present', (
        tester,
      ) async {
        Object? caught;

        await tester.pumpWidget(
          Builder(
            builder: (context) {
              try {
                GerakStageScope.of(context);
              } on Object catch (error) {
                caught = error;
              }
              return const SizedBox.shrink();
            },
          ),
        );

        expect(
          caught,
          isA<FlutterError>().having(
            (e) => e.message,
            'message',
            equals('GerakStageScope.of: no GerakStageScope above this context'),
          ),
        );
      });
    });

    group('maybeOf', () {
      testWidgets('returns null when no $GerakStageScope is present', (
        tester,
      ) async {
        GerakStage? resolved;
        var built = false;

        await tester.pumpWidget(
          Builder(
            builder: (context) {
              built = true;
              resolved = GerakStageScope.maybeOf(context);
              return const SizedBox.shrink();
            },
          ),
        );

        expect(built, isTrue);
        expect(resolved, isNull);
      });
    });

    group('updateShouldNotify', () {
      testWidgets(
        'notifies dependents only when $GerakStage instance changes',
        (tester) async {
          final stageA = GerakStage(clock: ManualClock());
          final stageB = GerakStage(clock: ManualClock());
          addTearDown(stageA.dispose);
          addTearDown(stageB.dispose);

          var builds = 0;
          GerakStage? seen;
          final child = Builder(
            builder: (context) {
              builds += 1;
              seen = GerakStageScope.of(context);
              return const SizedBox.shrink();
            },
          );

          await tester.pumpWidget(GerakStageScope(stage: stageA, child: child));
          expect(builds, equals(1));
          expect(identical(seen, stageA), isTrue);

          // Rebuilding with the identical stage does not notify dependents.
          await tester.pumpWidget(GerakStageScope(stage: stageA, child: child));
          expect(builds, equals(1));

          // Rebuilding with a different stage notifies dependents.
          await tester.pumpWidget(GerakStageScope(stage: stageB, child: child));
          expect(builds, equals(2));
          expect(identical(seen, stageB), isTrue);
        },
      );
    });

    group('widget defaults', () {
      testWidgets(
        'all six widgets resolve engine and reduced policy from $GerakStageScope',
        (tester) async {
          final clock = ManualClock();
          final stage = GerakStage(clock: clock, policy: MotionPolicy.reduced);
          addTearDown(stage.dispose);

          Widget buildAll({required bool toggled}) => Directionality(
            textDirection: TextDirection.ltr,
            child: GerakStageScope(
              stage: stage,
              child: Column(
                children: [
                  Eased(
                    opacity: toggled ? 0.5 : 1,
                    child: const SizedBox.square(dimension: 10),
                  ),
                  EasedValue.color(
                    value: toggled
                        ? const Color(0xFF0000FF)
                        : const Color(0xFFFF0000),
                    builder: (_, color, _) => ColoredBox(
                      key: const ValueKey('scope-swatch'),
                      color: color,
                      child: const SizedBox.square(dimension: 10),
                    ),
                  ),
                  GerakSwitcher(
                    child: toggled
                        ? const Text('B', key: ValueKey('b'))
                        : const Text('A', key: ValueKey('a')),
                  ),
                  RollingCount(toggled ? '2' : '1'),
                  SizedBox(
                    width: 200,
                    height: 40,
                    child: SwapText(toggled ? 'Hi' : 'Yo', enter: false),
                  ),
                  SizedBox(
                    width: 200,
                    height: 40,
                    child: TypedText(
                      text: toggled ? 'ab' : 'a',
                      onChanged: (_) {},
                      style: const TextStyle(fontSize: 16),
                      caret: const Color(0xFF000000),
                    ),
                  ),
                ],
              ),
            ),
          );

          await tester.pumpWidget(buildAll(toggled: false));
          expect(find.text('A'), findsOneWidget);
          expect(find.text('1'), findsOneWidget);

          await tester.pumpWidget(buildAll(toggled: true));
          clock.step(16);
          await tester.pump();

          final easedMoved = tester.widget<Moved>(
            find.descendant(
              of: find.byType(Eased),
              matching: find.byType(Moved),
            ),
          );
          expect(easedMoved.node.pose['opacity'], closeTo(0.5, 1e-6));
          expect(
            tester
                .widget<ColoredBox>(find.byKey(const ValueKey('scope-swatch')))
                .color,
            equals(const Color(0xFF0000FF)),
          );

          clock.step(40);
          await tester.pump();

          expect(find.text('B'), findsOneWidget);
          for (final moved in tester.widgetList<Moved>(
            find.descendant(
              of: find.byType(GerakSwitcher),
              matching: find.byType(Moved),
            ),
          )) {
            expect(moved.node.pose['scale'] ?? 1, closeTo(1, 1e-6));
          }

          expect(find.text('2'), findsOneWidget);
          final anyRolling = tester
              .widgetList<Moved>(
                find.descendant(
                  of: find.byType(RollingCount),
                  matching: find.byType(Moved),
                ),
              )
              .any(
                (m) =>
                    (m.node.pose['opacity'] ?? 1) > 0.01 &&
                    (m.node.pose['y'] ?? 0).abs() > 2,
              );
          expect(anyRolling, isFalse);

          final anySwapDisplaced = tester
              .widgetList<Moved>(
                find.descendant(
                  of: find.byType(SwapText),
                  matching: find.byType(Moved),
                ),
              )
              .any((m) => (m.node.pose['y'] ?? 0).abs() > 0.5);
          expect(anySwapDisplaced, isFalse);

          final anyTypedDropping = tester
              .widgetList<Moved>(
                find.descendant(
                  of: find.byType(TypedText),
                  matching: find.byType(Moved),
                ),
              )
              .any((m) => (m.node.pose['y'] ?? 0).abs() > 1);
          expect(anyTypedDropping, isFalse);

          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'omitting engine outside $GerakStageScope throws $FlutterError',
        (tester) async {
          Object? error;
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: Builder(
                builder: (_) =>
                    const Eased(child: SizedBox.square(dimension: 10)),
              ),
            ),
          );
          error = tester.takeException();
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
        },
      );
    });
  });
}
