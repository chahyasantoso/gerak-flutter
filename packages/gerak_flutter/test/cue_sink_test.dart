import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/cue_sink.dart';

void main() {
  group(GerakHapticCueSink, () {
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

    testWidgets('dispatches all 5 GerakHapticKinds via onHaptic', (
      tester,
    ) async {
      final dispatched = <GerakHapticKind>[];

      await tester.pumpWidget(
        GerakHapticCueSink(
          engine: engine,
          onHaptic: (kind) async => dispatched.add(kind),
          child: const SizedBox.shrink(),
        ),
      );

      for (final name in const [
        'light',
        'medium',
        'heavy',
        'tick',
        'vibrate',
      ]) {
        engine.cue(name);
      }
      clock.step(16);
      await tester.pump();

      expect(dispatched, const [
        GerakHapticKind.light,
        GerakHapticKind.medium,
        GerakHapticKind.heavy,
        GerakHapticKind.selection,
        GerakHapticKind.vibrate,
      ]);
    });

    testWidgets(
      'default mapping dispatches all 5 kinds to SystemChannels.platform',
      (tester) async {
        final calls = <MethodCall>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            calls.add(call);
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        await tester.pumpWidget(
          GerakHapticCueSink(engine: engine, child: const SizedBox.shrink()),
        );

        for (final name in const [
          'tap',
          'land',
          'impact',
          'selection',
          'vibrate',
        ]) {
          engine.cue(name);
        }
        clock.step(16);
        await tester.pump();

        expect(calls.map((c) => c.method).toList(), [
          'HapticFeedback.vibrate',
          'HapticFeedback.vibrate',
          'HapticFeedback.vibrate',
          'HapticFeedback.vibrate',
          'HapticFeedback.vibrate',
        ]);
        expect(calls.map((c) => c.arguments).toList(), [
          'HapticFeedbackType.lightImpact',
          'HapticFeedbackType.mediumImpact',
          'HapticFeedbackType.heavyImpact',
          'HapticFeedbackType.selectionClick',
          null,
        ]);
      },
    );

    testWidgets('ignores platform errors from haptic dispatcher gracefully', (
      tester,
    ) async {
      await tester.pumpWidget(
        GerakHapticCueSink(
          engine: engine,
          onHaptic: (_) => Future<void>.error(MissingPluginException('no-op')),
          child: const SizedBox.shrink(),
        ),
      );

      engine.cue('tap');
      clock.step(16);
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    testWidgets('supports custom mapping and invokes onCue for every cue', (
      tester,
    ) async {
      final cues = <CueEvent>[];
      final haptics = <GerakHapticKind>[];

      await tester.pumpWidget(
        GerakHapticCueSink(
          engine: engine,
          mapping: const {'boom': GerakHapticKind.heavy},
          onCue: cues.add,
          onHaptic: (kind) async => haptics.add(kind),
          child: const SizedBox.shrink(),
        ),
      );

      engine.cue('boom');
      engine.cue('unmapped');
      clock.step(16);
      await tester.pump();

      expect(cues.map((e) => e.name).toList(), ['boom', 'unmapped']);
      expect(haptics, [GerakHapticKind.heavy]);
    });

    testWidgets('suppresses onCue and haptics when enabled is false', (
      tester,
    ) async {
      final cues = <CueEvent>[];
      final haptics = <GerakHapticKind>[];

      await tester.pumpWidget(
        GerakHapticCueSink(
          engine: engine,
          enabled: false,
          onCue: cues.add,
          onHaptic: (kind) async => haptics.add(kind),
          child: const SizedBox.shrink(),
        ),
      );

      engine.cue('snap');
      clock.step(16);
      await tester.pump();

      expect(cues, isEmpty);
      expect(haptics, isEmpty);
    });

    testWidgets('resolves engine from GerakStageScope and rebinds on swap', (
      tester,
    ) async {
      final clockA = ManualClock(0);
      final stageA = GerakStage(clock: clockA);
      final clockB = ManualClock(0);
      final stageB = GerakStage(clock: clockB);
      addTearDown(stageA.dispose);
      addTearDown(stageB.dispose);

      final cues = <String>[];

      await tester.pumpWidget(
        GerakStageScope(
          stage: stageA,
          child: GerakHapticCueSink(
            onCue: (e) => cues.add('A:${e.name}'),
            onHaptic: (_) async {},
            child: const SizedBox.shrink(),
          ),
        ),
      );

      stageA.engine.cue('tick');
      clockA.step(16);
      await tester.pump();
      expect(cues, ['A:tick']);

      await tester.pumpWidget(
        GerakStageScope(
          stage: stageB,
          child: GerakHapticCueSink(
            onCue: (e) => cues.add('B:${e.name}'),
            onHaptic: (_) async {},
            child: const SizedBox.shrink(),
          ),
        ),
      );

      stageA.engine.cue('tick');
      clockA.step(16);
      stageB.engine.cue('land');
      clockB.step(16);
      await tester.pump();

      expect(cues, ['A:tick', 'B:land']);
    });

    testWidgets(
      'missing GerakStageScope throws FlutterError without LateInitializationError',
      (tester) async {
        await tester.pumpWidget(
          const GerakHapticCueSink(child: SizedBox.shrink()),
        );

        final error = tester.takeException();
        expect(error, isA<FlutterError>());
        expect(error.toString(), contains('GerakStageScope'));

        // Rebuilding or unmounting after failed initialization must not throw LateInitializationError.
        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('rebinds cleanly when engine swaps in didUpdateWidget', (
      tester,
    ) async {
      final secondClock = ManualClock(0);
      final secondEngine = createEngine<Object?>(
        clock: secondClock,
        writer: WidgetWriter(),
      );
      addTearDown(secondEngine.dispose);

      final received = <String>[];

      await tester.pumpWidget(
        GerakHapticCueSink(
          engine: engine,
          onCue: (e) => received.add(e.name),
          onHaptic: (_) async {},
          child: const SizedBox.shrink(),
        ),
      );

      engine.cue('tap');
      clock.step(16);
      await tester.pump();
      expect(received, ['tap']);

      await tester.pumpWidget(
        GerakHapticCueSink(
          engine: secondEngine,
          onCue: (e) => received.add(e.name),
          onHaptic: (_) async {},
          child: const SizedBox.shrink(),
        ),
      );

      engine.cue('ignored');
      clock.step(16);
      secondEngine.cue('impact');
      secondClock.step(16);
      await tester.pump();

      expect(received, ['tap', 'impact']);
    });

    testWidgets('unsubscribes from engine cues on dispose', (tester) async {
      final received = <String>[];

      await tester.pumpWidget(
        GerakHapticCueSink(
          engine: engine,
          onCue: (e) => received.add(e.name),
          onHaptic: (_) async {},
          child: const SizedBox.shrink(),
        ),
      );

      await tester.pumpWidget(const SizedBox.shrink());

      engine.cue('heavy');
      clock.step(16);
      await tester.pump();

      expect(received, isEmpty);
    });
  });
}
