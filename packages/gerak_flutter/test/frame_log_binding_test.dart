import 'dart:ui' show FrameTiming;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' show expect, isNotNull, test;
import 'package:flutter_test/flutter_test.dart' as t;
import 'package:gerak_flutter/gerak_flutter.dart';

// On the app's own binding, so in a file of its own with no widget tests.
void main() {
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
