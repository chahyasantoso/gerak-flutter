import 'dart:developer' as dev show Timeline;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/steady_frames.dart' show refreshClock;
import 'package:gerak_flutter/src/thread/refresh_clock.dart';

import 'support/held_refresh_clock.dart';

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

  group('a picture at 120 Hz', () {
    const refresh = Duration(microseconds: 8333);

    /// Draws a frame, skips a refresh, and draws a frame that is [work] long.
    HeldRefreshClock draw(Duration work, {required Duration from}) {
      final clock = HeldRefreshClock(from);
      refreshClock = clock;
      addTearDown(() => refreshClock = const RefreshClock());
      for (var turn = 0; turn < 3; turn++) {
        clock.now = from + refresh * turn;
        if (turn == 2) {
          clock.waits.clear();
          binding.scheduleFrameCallback((_) => clock.now += work);
        }
        binding
          ..handleBeginFrame(clock.now + refresh)
          ..handleDrawFrame();
      }
      return clock;
    }

    testWidgets('waits for its turn when it is done early, once', (
      tester,
    ) async {
      const work = Duration(milliseconds: 3);
      final start = futureStart(6);
      final clock = draw(work, from: start);
      expect(clock.waits, [refresh - work]);
      expect(clock.now, start + refresh * 3);
      expect(binding.heldBack, refresh - work);

      expect(binding.sendFramesToEngine, isTrue);
      expect(clock.waits, hasLength(1));
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('is sent at once when it is done late', (tester) async {
      final clock = draw(const Duration(milliseconds: 9), from: futureStart(7));
      expect(clock.waits, isEmpty);
      expect(binding.heldBack, Duration.zero);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('never waits on another platform', (tester) async {
      final clock = draw(const Duration(milliseconds: 3), from: futureStart(8));
      expect(clock.waits, isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
