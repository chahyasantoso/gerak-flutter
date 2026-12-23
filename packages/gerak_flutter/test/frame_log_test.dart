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
      'FRAMES   #4 at 0.40 after 8.0, wait 0.0, UI 20.0, GPU 4.0 | picture taken',
    ]);

    log.stop();
    log.begin('off');
    log.end();
    await tester.pump(const Duration(seconds: 2));
    expect(reports, hasLength(1));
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
}
