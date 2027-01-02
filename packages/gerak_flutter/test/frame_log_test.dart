import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

/// Hands out times for the frame just drawn, as the engine would.
void _time(
  WidgetTester tester, {
  required int vsyncMs,
  int uiMs = 4,
  int gpuMs = 4,
}) {
  final vsync = vsyncMs * 1000;
  SchedulerBinding.instance.platformDispatcher.onReportTimings!([
    FrameTiming(
      vsyncStart: vsync,
      buildStart: vsync,
      buildFinish: vsync + uiMs * 1000,
      rasterStart: vsync + uiMs * 1000,
      rasterFinish: vsync + (uiMs + gpuMs) * 1000,
      rasterFinishWallTime: vsync + (uiMs + gpuMs) * 1000,
      frameNumber: tester.binding.platformDispatcher.frameData.frameNumber,
    ),
  ]);
}

void main() {
  testWidgets('reports the slow frames of a stretch, with what was noted', (
    tester,
  ) async {
    final reports = <FrameReport>[];
    final log = FrameLog(onReport: reports.add);
    await tester.pumpWidget(const SizedBox());
    log.begin('before it is on');
    log.start();
    addTearDown(log.stop);
    var at = 0.0;
    log.begin('open page', progress: () => at);
    for (var i = 0; i < 10; i += 1) {
      at = i / 10;
      if (i == 4) log.note('picture taken');
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 8));
      _time(tester, vsyncMs: 1000 + i * 8, uiMs: i == 4 ? 20 : 4);
    }
    log.end();
    expect(reports, isEmpty, reason: 'times come late');
    await tester.pump(const Duration(seconds: 2));

    final report = reports.single;
    expect(report.what, 'open page');
    expect(report.frames, hasLength(10));
    expect(report.period, 8);
    final (index, frame) = report.slow.single;
    expect(index, 4);
    expect((frame.progress, frame.ui, frame.gpu), (0.4, 20, 4));
    expect(frame.notes, ['picture taken']);
    expect(frame.parts, isNull, reason: 'not on a FrameLogBinding');
    expect(report.lines, [
      'FRAMES open page: 10 of 8.0 ms, 1 slow, worst UI 20.0, GPU 4.0',
      'FRAMES   middle (0.1 to 0.9): 9 frames, longest gap 8.0, worst GPU 4.0',
      'FRAMES   #4 at 0.40 after 8.0, wait 0.0, UI 20.0, GPU 4.0 | picture taken',
    ]);

    log.stop();
    log.begin('off');
    log.end();
    await tester.pump(const Duration(seconds: 2));
    expect(reports, hasLength(1));
  });

  test('tells the screen\'s pace when most frames come late', () {
    final report = FrameReport('open page', [
      for (var i = 0; i < 30; i += 1)
        FrameNote()
          ..since = i % 4 == 0 ? 8.4 : 16.7
          ..ui = 10,
    ]);
    expect(report.period, 8.4);
    expect(report.slow, hasLength(30));
  });

  testWidgets('a wait in which no frame was asked for is not slow', (
    tester,
  ) async {
    final reports = <FrameReport>[];
    final log = FrameLog(onReport: reports.add);
    await tester.pumpWidget(const SizedBox());
    log.start();
    addTearDown(log.stop);
    var at = 0.0;
    var vsync = 1000;
    // Draws a frame, and asks for the next one as it does, as motion under way would.
    Future<void> frame({int after = 8, required bool more}) async {
      tester.binding.scheduleFrame();
      if (more) {
        tester.binding.scheduleFrameCallback((_) {
          tester.binding.addPostFrameCallback(
            (_) => tester.binding.scheduleFrame(),
          );
        });
      }
      await tester.pump(Duration(milliseconds: after));
      _time(tester, vsyncMs: vsync += after);
    }

    log.begin('move', progress: () => at);
    for (var i = 0; i <= 10; i += 1) {
      at = i / 10;
      await frame(after: i == 5 ? 50 : 8, more: i < 10);
    }
    log.end();
    await frame(after: 125, more: false);
    await tester.pump(const Duration(seconds: 2));

    final report = reports.single;
    expect(
      [for (final f in report.frames) f.idle],
      [for (var i = 0; i < 11; i += 1) false, true],
    );
    expect(report.frames.last.since, 125);
    expect([for (final (i, _) in report.slow) i], [5]);
    expect(
      report.lines[1],
      'FRAMES   middle (0.1 to 0.9): 10 frames, longest gap 50.0, worst GPU 4.0',
    );
  });

  test(
    'the middle has a step that leaps over it, and none without progress',
    () {
      FrameNote note(double at, double since) => FrameNote()
        ..progress = at
        ..since = since;
      final leap = FrameReport('open page', [
        note(0, 0),
        note(0.05, 8),
        note(0.95, 90),
        note(1, 8),
      ]);
      expect([for (final f in leap.middle) f.since], [90]);
      final plain = FrameReport('drag', [note(0, 0), note(0, 8)]);
      expect(plain.middle, isEmpty);
      expect(plain.lines, hasLength(1));
    },
  );

  testWidgets('a page a Hero measures starts from 0', (tester) async {
    final reports = <FrameReport>[];
    final log = FrameLog(onReport: reports.add);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: nav,
        color: const Color(0xFFFFFFFF),
        navigatorObservers: [log.observer, HeroController()],
        onGenerateRoute: (settings) => GerakPageRoute<void>(
          settings: settings,
          builder: (_) => const SizedBox.expand(),
        ),
      ),
    );
    log.start();
    addTearDown(log.stop);
    nav.currentState!.pushNamed('/detail');
    await tester.pump();
    _time(tester, vsyncMs: 1000);
    await tester.pump(const Duration(milliseconds: 8));
    _time(tester, vsyncMs: 1008);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    final frames = reports.single.frames;
    expect(frames.first.progress, 0);
    expect(frames[1].progress, inExclusiveRange(0, 0.1));
  });

  testWidgets('follows the pages of a navigator, there and back', (
    tester,
  ) async {
    final reports = <String>[];
    final log = FrameLog(onReport: (report) => reports.add(report.what));
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: nav,
        color: const Color(0xFFFFFFFF),
        navigatorObservers: [log.observer],
        onGenerateRoute: (settings) => GerakPageRoute<void>(
          settings: settings,
          builder: (_) => const SizedBox.expand(),
        ),
      ),
    );
    nav.currentState!.pushNamed('/quiet');
    await tester.pumpAndSettle();
    log.start();
    addTearDown(log.stop);
    nav.currentState!.pushNamed('/detail');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(reports, ['open /detail']);
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    // Pushed while the log was off.
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(reports, ['open /detail', 'back from /detail', 'back from /quiet']);
  });

  testWidgets('measures since from frame time stamps, not uneven vsync gaps', (
    tester,
  ) async {
    final reports = <FrameReport>[];
    final log = FrameLog(onReport: reports.add);
    await tester.pumpWidget(const SizedBox());
    log.start();
    addTearDown(log.stop);
    const vsyncSteps = [17, 17, 8, 26, 17, 17, 17, 17];
    var vsync = 1000;
    log.begin('steady');
    for (final step in vsyncSteps) {
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 17));
      vsync += step;
      _time(tester, vsyncMs: vsync);
    }
    log.end();
    await tester.pump(const Duration(seconds: 2));

    final report = reports.single;
    expect([for (final f in report.frames.skip(1)) f.since], everyElement(17));
    expect(report.slow, isEmpty);
  });

  testWidgets('change follows the move and then the rest after it', (
    tester,
  ) async {
    final reports = <FrameReport>[];
    final log = FrameLog(onReport: reports.add);
    await tester.pumpWidget(const SizedBox());
    log.start();
    addTearDown(log.stop);

    log.change(
      'idle > ready',
      moves: const Duration(milliseconds: 500),
      rest: const Duration(milliseconds: 600),
    );
    tester.binding.scheduleFrame();
    await tester.pump(const Duration(milliseconds: 16));
    _time(tester, vsyncMs: 1000);

    // Move ends at 500 ms; 'idle > ready, after' begins.
    await tester.pump(const Duration(milliseconds: 500));
    tester.binding.scheduleFrame();
    await tester.pump(const Duration(milliseconds: 16));
    _time(tester, vsyncMs: 1516);

    // Rest ends at 600 ms after move; wait for both reports.
    await tester.pump(const Duration(seconds: 3));

    expect(
      [for (final r in reports) r.what],
      ['idle > ready', 'idle > ready, after'],
    );
    expect(reports[0].frames, hasLength(1));
    expect(reports[1].frames, hasLength(1));
  });

  testWidgets('another change or begin ends the stretch and cancels timers', (
    tester,
  ) async {
    final reports = <FrameReport>[];
    final log = FrameLog(onReport: reports.add);
    await tester.pumpWidget(const SizedBox());
    log.start();
    addTearDown(log.stop);

    log.change(
      'a > b',
      moves: const Duration(milliseconds: 500),
      rest: const Duration(milliseconds: 500),
    );
    await tester.pump(const Duration(milliseconds: 200));
    log.change(
      'b > c',
      moves: const Duration(milliseconds: 400),
      rest: const Duration(milliseconds: 400),
    );
    await tester.pump(const Duration(milliseconds: 200));
    log.begin('manual');
    await tester.pump(const Duration(milliseconds: 200));
    log.end();
    await tester.pump(const Duration(seconds: 3));

    expect([for (final r in reports) r.what], ['a > b', 'b > c', 'manual']);
  });

  testWidgets('stop cancels pending change timers', (tester) async {
    final reports = <FrameReport>[];
    final log = FrameLog(onReport: reports.add);
    await tester.pumpWidget(const SizedBox());
    log.start();

    log.change(
      'a > b',
      moves: const Duration(milliseconds: 500),
      rest: const Duration(milliseconds: 500),
    );
    log.stop();
    await tester.pump(const Duration(seconds: 5));
    expect(reports, isEmpty);
  });

  test('computes lateCount, averageFrame, and spreads ignoring idle gaps', () {
    FrameNote note({
      required double since,
      required double ui,
      required double gpu,
      bool idle = false,
    }) => FrameNote()
      ..since = since
      ..ui = ui
      ..gpu = gpu
      ..idle = idle;

    // Period is 10 ms (10th percentile of steps: [10, 10, 10, 10, 20, 30, 100]).
    // Non-idle steps: [10, 10, 10, 10, 20, 30] -> mean 15.0, median 10 (idx 3), p90 30 (idx 5), max 30.
    // Late frames (!idle && since > 15): 20 and 30 -> 2.
    final report = FrameReport('move', [
      note(since: 0, ui: 2, gpu: 1),
      note(since: 10, ui: 3, gpu: 2),
      note(since: 10, ui: 4, gpu: 3),
      note(since: 10, ui: 5, gpu: 4),
      note(since: 10, ui: 6, gpu: 5),
      note(since: 20, ui: 12, gpu: 8),
      note(since: 30, ui: 18, gpu: 14),
      note(since: 100, ui: 2, gpu: 1, idle: true),
    ]);

    expect(report.period, 10);
    expect(report.lateCount, 2);
    expect(report.averageFrame, 15.0);
    expect(report.gap, const FrameSpread(median: 10, p90: 30, max: 30));
    expect(report.ui, const FrameSpread(median: 5, p90: 18, max: 18));
    expect(report.gpu, const FrameSpread(median: 4, p90: 14, max: 14));
  });

  testWidgets('reads counters at start and end of each stretch', (
    tester,
  ) async {
    var skipped = 10;
    final reports = <FrameReport>[];
    final log = FrameLog(
      onReport: reports.add,
      counters: {'3D pictures skipped': () => skipped},
    );
    await tester.pumpWidget(const SizedBox());
    log.start();
    addTearDown(log.stop);

    log.begin('spin');
    skipped += 3;
    log.end();
    // Changes after end() do not count toward the ended stretch.
    skipped += 5;
    await tester.pump(const Duration(seconds: 2));

    expect(reports.single.counters, {'3D pictures skipped': 3});
  });

  test('shows held in line and JSON only when over 0.05 ms', () {
    final shown = FrameNote()
      ..ui = 4.0
      ..gpu = 3.0
      ..held = 3.2;
    expect('$shown', contains(', held 3.2'));
    final shownReport = FrameReport('move', [shown..ui = 20]);
    expect(shownReport.jsonLines.last, contains('"held":3.2'));

    final tiny = FrameNote()
      ..ui = 20.0
      ..gpu = 3.0
      ..held = 0.05;
    expect('$tiny', isNot(contains('held')));
    final tinyReport = FrameReport('move', [tiny]);
    expect(tinyReport.jsonLines.last, isNot(contains('"held"')));
  });
}
