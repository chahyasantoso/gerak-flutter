import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

void main() {
  group(GerakTickerScope, () {
    late ManualClock clock;
    late Engine<GerakNode> engine;

    setUp(() {
      clock = ManualClock();
      engine = createEngine(clock: clock, writer: WidgetWriter());
    });

    tearDown(() {
      engine.dispose();
    });

    testWidgets(
      'keeps bound running times active while ambient $TickerMode is enabled',
      (tester) async {
        final timeA = engine.pausableTime();
        final timeB = engine.pausableTime();

        await tester.pumpWidget(
          GerakTickerScope(
            times: [timeA, timeB],
            child: const SizedBox.shrink(),
          ),
        );

        expect(timeA.running, isTrue);
        expect(timeB.running, isTrue);

        clock.step(40);
        expect(timeA.current, 40);
        expect(timeB.current, 40);
      },
    );

    testWidgets(
      'pauses bound running times when $TickerMode is disabled and resumes them when re-enabled',
      (tester) async {
        final scopedA = engine.pausableTime();
        final scopedB = engine.pausableTime();
        final unscoped = engine.pausableTime();

        Widget buildTree({required bool enabled}) => TickerMode(
          enabled: enabled,
          child: GerakTickerScope(
            times: [scopedA, scopedB],
            child: const SizedBox.shrink(),
          ),
        );

        await tester.pumpWidget(buildTree(enabled: true));
        clock.step(25);
        expect(scopedA.current, 25);
        expect(scopedB.current, 25);
        expect(unscoped.current, 25);

        await tester.pumpWidget(buildTree(enabled: false));
        expect(scopedA.running, isFalse);
        expect(scopedB.running, isFalse);
        expect(unscoped.running, isTrue);

        clock.step(100);
        expect(scopedA.current, 25);
        expect(scopedB.current, 25);
        expect(unscoped.current, 125);

        await tester.pumpWidget(buildTree(enabled: true));
        expect(scopedA.running, isTrue);
        expect(scopedB.running, isTrue);

        clock.step(35);
        expect(scopedA.current, 60);
        expect(scopedB.current, 60);
        expect(unscoped.current, 160);
      },
    );

    testWidgets(
      'pauses running times immediately when mounted under a disabled $TickerMode',
      (tester) async {
        final time = engine.pausableTime();

        await tester.pumpWidget(
          TickerMode(
            enabled: false,
            child: GerakTickerScope(
              times: [time],
              child: const SizedBox.shrink(),
            ),
          ),
        );

        expect(time.running, isFalse);

        await tester.pumpWidget(
          TickerMode(
            enabled: true,
            child: GerakTickerScope(
              times: [time],
              child: const SizedBox.shrink(),
            ),
          ),
        );

        expect(time.running, isTrue);
      },
    );

    testWidgets(
      'preserves times already paused by the app across $TickerMode toggles',
      (tester) async {
        final runningTime = engine.pausableTime();
        final appPausedTime = engine.pausableTime()..pause();

        Widget buildTree({required bool enabled}) => TickerMode(
          enabled: enabled,
          child: GerakTickerScope(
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
      'resumes removed scope-paused times and pauses newly added running times on update while disabled',
      (tester) async {
        final removedScopePaused = engine.pausableTime();
        final keptScopePaused = engine.pausableTime();
        final removedAppPaused = engine.pausableTime()..pause();

        Widget buildTree({
          required bool enabled,
          required List<PausableTime> times,
        }) => TickerMode(
          enabled: enabled,
          child: GerakTickerScope(times: times, child: const SizedBox.shrink()),
        );

        await tester.pumpWidget(
          buildTree(
            enabled: false,
            times: [removedScopePaused, keptScopePaused, removedAppPaused],
          ),
        );
        expect(removedScopePaused.running, isFalse);
        expect(keptScopePaused.running, isFalse);
        expect(removedAppPaused.running, isFalse);

        final addedRunning = engine.pausableTime();
        final addedAppPaused = engine.pausableTime()..pause();

        await tester.pumpWidget(
          buildTree(
            enabled: false,
            times: [keptScopePaused, addedRunning, addedAppPaused],
          ),
        );

        expect(removedScopePaused.running, isTrue);
        expect(removedAppPaused.running, isFalse);
        expect(keptScopePaused.running, isFalse);
        expect(addedRunning.running, isFalse);
        expect(addedAppPaused.running, isFalse);

        await tester.pumpWidget(
          buildTree(
            enabled: true,
            times: [keptScopePaused, addedRunning, addedAppPaused],
          ),
        );

        expect(keptScopePaused.running, isTrue);
        expect(addedRunning.running, isTrue);
        expect(addedAppPaused.running, isFalse);
      },
    );

    testWidgets(
      'resumes scope-paused times on dispose without resuming app-paused times',
      (tester) async {
        final scopePaused = engine.pausableTime();
        final appPaused = engine.pausableTime()..pause();

        await tester.pumpWidget(
          TickerMode(
            enabled: false,
            child: GerakTickerScope(
              times: [scopePaused, appPaused],
              child: const SizedBox.shrink(),
            ),
          ),
        );

        expect(scopePaused.running, isFalse);
        expect(appPaused.running, isFalse);

        await tester.pumpWidget(const SizedBox.shrink());

        expect(scopePaused.running, isTrue);
        expect(appPaused.running, isFalse);
      },
    );
  });
}
