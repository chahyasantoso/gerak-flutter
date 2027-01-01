import 'dart:ui' show FrameTiming;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' show expect, isNotNull, test;
import 'package:flutter_test/flutter_test.dart' as t;
import 'package:gerak_flutter/gerak_flutter.dart';

// On the app's own binding, so in a file of its own with no widget tests.
void main() {
  test('uses vsyncStart for a warm-up frame with no time stamp', () async {
    final binding = FrameLogBinding.ensureInitialized();
    final reports = <FrameReport>[];
    final log = FrameLog(onReport: reports.add)..start();
    log.begin('warm-up');

    binding.handleBeginFrame(null);
    binding.handleDrawFrame();
    binding.platformDispatcher.onReportTimings!([
      FrameTiming(
        vsyncStart: 5000000,
        buildStart: 5000000,
        buildFinish: 5004000,
        rasterStart: 5004000,
        rasterFinish: 5008000,
        rasterFinishWallTime: 5008000,
        frameNumber: binding.platformDispatcher.frameData.frameNumber,
      ),
    ]);

    binding.handleBeginFrame(const Duration(microseconds: 5016000));
    binding.handleDrawFrame();
    binding.platformDispatcher.onReportTimings!([
      FrameTiming(
        vsyncStart: 5016000,
        buildStart: 5016000,
        buildFinish: 5020000,
        rasterStart: 5020000,
        rasterFinish: 5024000,
        rasterFinishWallTime: 5024000,
        frameNumber: binding.platformDispatcher.frameData.frameNumber,
      ),
    ]);

    log.end();
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(reports.single.frames[1].since, 16);
    log.stop();
  });

  test('FrameLogBinding times the parts of a frame', () async {
    final binding = FrameLogBinding.ensureInitialized();
    expect(binding, t.isA<FrameLogBinding>());
    expect(FrameLogBinding.ensureInitialized(), t.same(binding));

    final reports = <FrameReport>[];
    final log = FrameLog(onReport: reports.add)..start();
    log.begin('first frame');
    binding.attachRootWidget(
      binding.wrapWithDefaultView(
        Builder(
          builder: (_) {
            final watch = Stopwatch()..start();
            while (watch.elapsedMilliseconds < 12) {}
            return const SizedBox.expand();
          },
        ),
      ),
    );
    const MethodChannel('gerak/test').invokeMethod<void>('hello').ignore();
    binding.handleBeginFrame(Duration.zero);
    binding.handleDrawFrame();
    binding.platformDispatcher.onReportTimings!([
      FrameTiming(
        vsyncStart: 0,
        buildStart: 0,
        buildFinish: 14000,
        rasterStart: 14000,
        rasterFinish: 15000,
        rasterFinishWallTime: 15000,
        frameNumber: binding.platformDispatcher.frameData.frameNumber,
      ),
    ]);
    log.end();
    await Future<void>.delayed(const Duration(seconds: 2));
    final frame = reports.single.frames.first;
    expect(frame.parts, isNotNull);
    expect(frame.parts!.build, t.greaterThanOrEqualTo(0));
    expect(frame.parts!.layout, t.greaterThanOrEqualTo(0));
    expect(frame.notes, t.contains('to gerak/test'));
    expect('$frame', t.contains('layout'));
    log.stop();
  });
}
