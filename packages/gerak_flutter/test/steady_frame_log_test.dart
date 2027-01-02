import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' as t;
import 'package:flutter_test/flutter_test.dart' show expect, test;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/steady_frames.dart' show refreshClock;
import 'package:gerak_flutter/src/thread/refresh_clock.dart';

import 'support/held_refresh_clock.dart';

class _LoggedSteadyBinding extends FrameLogBinding with SteadyFrames {}

// On its own binding, so in a file of its own with no widget tests.
void main() {
  test('the wait for a picture\'s turn is no work of the frame', () async {
    const refresh = Duration(microseconds: 8333);
    final clock = HeldRefreshClock(Duration.zero);
    refreshClock = clock;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      final binding = _LoggedSteadyBinding();
      binding.attachRootWidget(
        binding.wrapWithDefaultView(const SizedBox.expand()),
      );
      // Warm-up frame so the first widget build does not skew the timing below.
      binding
        ..handleBeginFrame(null)
        ..handleDrawFrame();
      final reports = <FrameReport>[];
      final log = FrameLog(onReport: reports.add)..start();
      log.begin('steady');

      // A frame, a refresh that is skipped, and a frame that is done at once and so waits for a
      // whole refresh.
      for (var turn = 0; turn < 3; turn++) {
        clock.now = refresh * (100 + turn);
        binding
          ..handleBeginFrame(clock.now + refresh)
          ..handleDrawFrame();
      }
      const heldMs = 8.333;

      // The engine counts the wait as the UI thread's work.
      const buildMs = 10;
      binding.platformDispatcher.onReportTimings!([
        FrameTiming(
          vsyncStart: 0,
          buildStart: 0,
          buildFinish: buildMs * 1000,
          rasterStart: buildMs * 1000,
          rasterFinish: (buildMs + 2) * 1000,
          rasterFinishWallTime: (buildMs + 2) * 1000,
          frameNumber: binding.platformDispatcher.frameData.frameNumber,
        ),
      ]);

      log.end();
      await Future<void>.delayed(const Duration(seconds: 2));
      final frame = reports.single.frames.first;
      expect(frame.held, t.closeTo(heldMs, 0.01));
      expect(frame.ui, t.closeTo(buildMs - heldMs, 0.01));
      // The held clock waited without taking any time, so nothing is left of it.
      expect(frame.parts!.send, 0);
      log.stop();
    } finally {
      refreshClock = const RefreshClock();
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
