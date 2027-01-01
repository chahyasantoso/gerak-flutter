import 'dart:developer' as dev show Timeline;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with SteadyFrames {}

void main() {
  final binding = _Binding();

  Duration futureStart(int hours) =>
      Duration(microseconds: dev.Timeline.now) + Duration(hours: hours);

  /// How far apart the frames are drawn, in microseconds, on a screen that refreshes every
  /// [refresh] microseconds while something keeps moving.
  Set<int> gaps(int refresh, {required Duration from}) {
    final drawn = <int>[];
    late int next;
    void move(Duration _) {
      drawn.add(binding.currentSystemFrameTimeStamp.inMicroseconds);
      next = binding.scheduleFrameCallback(move);
    }

    next = binding.scheduleFrameCallback(move);
    for (var i = 0; i < 24; i++) {
      binding
        ..handleBeginFrame(from + Duration(microseconds: refresh * i))
        ..handleDrawFrame();
    }
    binding.cancelFrameCallbackWithId(next);
    return {for (var i = 1; i < drawn.length; i++) drawn[i] - drawn[i - 1]};
  }

  testWidgets('draws every second refresh at 120 Hz', (tester) async {
    expect(gaps(8333, from: futureStart(1)), {16666});
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('draws each refresh at 90 and 60 Hz', (tester) async {
    expect(gaps(11111, from: futureStart(2)), {11111});
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('leaves other platforms as they are', (tester) async {
    expect(gaps(8333, from: futureStart(3)), {8333});
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('runs no frame callback on a refresh that is waited for', (
    tester,
  ) async {
    final start = futureStart(4);
    var ran = 0;
    binding.scheduleFrameCallback((_) => ran++);
    binding
      ..handleBeginFrame(start)
      ..handleDrawFrame();
    expect(ran, 1);

    binding.scheduleFrameCallback((_) => ran++);
    binding
      ..handleBeginFrame(start + const Duration(microseconds: 8333))
      ..handleDrawFrame();
    expect(ran, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('a frame that makes up for a long one gets the time it is due', (
    tester,
  ) async {
    // Long enough ago that the next frame's turn has begun.
    final start =
        Duration(microseconds: dev.Timeline.now) -
        const Duration(milliseconds: 20);
    binding
      ..handleBeginFrame(start)
      ..handleDrawFrame()
      ..handleBeginFrame(start + const Duration(microseconds: 8333))
      ..handleDrawFrame();
    // Whole steps of two refreshes, however long the test itself took.
    final moved = binding.currentSystemFrameTimeStamp - start;
    expect(moved, greaterThan(Duration.zero));
    expect(moved.inMicroseconds % (2 * 8333), 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
