import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/src/frame_pace.dart';

/// Runs [FramePace] on a model of a phone that refreshes every [refresh] microseconds, needs to be
/// asked 1 ms before a refresh, and offers nothing while a frame is being worked on.
///
/// Returns the gaps between drawn frames' due times, in microseconds.
List<int> _run(
  List<double> workMs, {
  int refresh = 8333,
  int Function(int turn)? jitter,
}) {
  final pace = FramePace();
  final due = <int>[];
  var turn = refresh * 100;
  var time = turn;
  while (due.length < workMs.length) {
    time = math.max(time, turn);
    final offered = turn + refresh + (jitter?.call(turn) ?? 0);
    final nextTurn = ((time + 1000 + refresh - 1) ~/ refresh) * refresh;
    switch (pace.offer(
      Duration(microseconds: offered),
      now: Duration(microseconds: time),
    )) {
      case DrawNow(due: final stamp):
        due.add(stamp.inMicroseconds);
        time += (workMs[due.length - 1] * 1000).round();
      case WaitForNext():
        break;
    }
    turn = nextTurn;
  }
  return [for (var i = 1; i < due.length; i++) due[i] - due[i - 1]];
}

void main() {
  const refresh120 = 8333;

  test('holds an even 2-refresh pace for steady work at 120 Hz', () {
    for (final ms in [4.0, 14.5, 18.0]) {
      final gaps = _run(List.filled(12, ms));
      expect(gaps, everyElement(refresh120 * 2), reason: 'steady $ms ms');
    }
  });

  test('makes up for a single long frame without losing a turn', () {
    for (final long in [14.8, 15.2, 15.6, 15.9, 16.5, 17.0, 19.0, 24.0]) {
      final gaps = _run([...List.filled(8, 4.0), long, ...List.filled(8, 4.0)]);
      expect(gaps, everyElement(refresh120 * 2), reason: 'long $long ms');
    }
  });

  test('skips one whole step after a 45 ms frame', () {
    final gaps = _run([...List.filled(8, 4.0), 45.0, ...List.filled(8, 4.0)]);
    expect(gaps, [
      ...List.filled(8, refresh120 * 2),
      refresh120 * 4,
      ...List.filled(7, refresh120 * 2),
    ]);
  });

  test('stays even and never goes backwards under vsync jitter', () {
    const longFrames = [14.8, 15.2, 15.6, 15.9, 16.5, 17.0, 19.0, 24.0];
    for (final amount in [1, 5, 30, 200]) {
      for (final sign in [-1, 1]) {
        for (final long in longFrames) {
          final gaps = _run(
            [...List.filled(8, 4.0), long, ...List.filled(8, 4.0)],
            jitter: (turn) =>
                ((turn ~/ refresh120).isEven ? sign : -sign) * amount,
          );
          for (final gap in gaps) {
            expect(
              (gap - refresh120 * 2).abs(),
              lessThanOrEqualTo(1000),
              reason: 'jitter ${sign * amount} us, long $long ms, gaps $gaps',
            );
          }
        }
      }
    }
  });

  test('draws every refresh as offered on 90 Hz and 60 Hz screens', () {
    for (final refresh in [11111, 16667]) {
      final pace = FramePace();
      for (var i = 0; i < 12; i++) {
        final offered = Duration(microseconds: refresh * (i + 1));
        final now = Duration(microseconds: refresh * i);
        final turn = pace.offer(offered, now: now);
        expect(turn, isA<DrawNow>());
        expect((turn as DrawNow).due, offered);
        expect(
          pace.holdBack(now: now + const Duration(milliseconds: 3)),
          Duration.zero,
          reason: 'refresh $refresh us must never hold back',
        );
      }
    }
  });

  group('holdBack', () {
    test('is zero on the first frame before refresh rate is known', () {
      final pace = FramePace();
      pace.offer(
        const Duration(microseconds: refresh120 * 2),
        now: const Duration(microseconds: refresh120),
      );
      expect(
        pace.holdBack(now: const Duration(microseconds: refresh120 + 3000)),
        Duration.zero,
      );
    });

    test('holds back a light frame at 120 Hz and not a heavy one', () {
      final pace = FramePace();
      // Frame 0.
      pace.offer(
        const Duration(microseconds: refresh120 * 101),
        now: const Duration(microseconds: refresh120 * 100),
      );
      // In-between refresh teaches _refresh = 8333 us.
      expect(
        pace.offer(
          const Duration(microseconds: refresh120 * 102),
          now: const Duration(microseconds: refresh120 * 101),
        ),
        isA<WaitForNext>(),
      );
      // Frame 1: due at 103 * refresh120, started at 102 * refresh120.
      expect(
        pace.offer(
          const Duration(microseconds: refresh120 * 103),
          now: const Duration(microseconds: refresh120 * 102),
        ),
        isA<DrawNow>(),
      );
      // Light frame finishes 3 ms after start -> 5333 us before due.
      expect(
        pace.holdBack(
          now: const Duration(microseconds: refresh120 * 102 + 3000),
        ),
        const Duration(microseconds: refresh120 - 3000),
      );
      // Heavy frame finishes after due -> zero.
      expect(
        pace.holdBack(
          now: const Duration(microseconds: refresh120 * 103 + 2000),
        ),
        Duration.zero,
      );
      // More than one refresh early (e.g. clock mismatch) -> zero.
      expect(
        pace.holdBack(now: const Duration(microseconds: refresh120 * 102 - 1)),
        Duration.zero,
      );
    });

    test('holds back a light frame that makes up for a long one', () {
      final pace = FramePace();
      pace.offer(
        const Duration(microseconds: refresh120 * 101),
        now: const Duration(microseconds: refresh120 * 100),
      );
      // Long frame took 18 ms: offered is 102 * refresh120, now is 102 * refresh120 + 1334.
      final turn = pace.offer(
        const Duration(microseconds: refresh120 * 102),
        now: const Duration(microseconds: refresh120 * 102 + 1334),
      );
      expect(turn, isA<DrawNow>());
      expect(
        (turn as DrawNow).due,
        const Duration(microseconds: refresh120 * 103),
      );
      // Make-up frame takes 4 ms, finishing at 102 * refresh120 + 5334 -> 2999 us before due.
      expect(
        pace.holdBack(
          now: const Duration(microseconds: refresh120 * 102 + 5334),
        ),
        const Duration(microseconds: refresh120 - 5334),
      );
    });

    test(
      'clears refresh when screen drops from 120 to 60 Hz and resumes at 120',
      () {
        final pace = FramePace();
        var t = refresh120 * 100;
        // Establish 120 Hz.
        pace.offer(
          Duration(microseconds: t + refresh120),
          now: Duration(microseconds: t),
        );
        t += refresh120;
        expect(
          pace.offer(
            Duration(microseconds: t + refresh120),
            now: Duration(microseconds: t),
          ),
          isA<WaitForNext>(),
        );
        t += refresh120;
        expect(
          pace.offer(
            Duration(microseconds: t + refresh120),
            now: Duration(microseconds: t),
          ),
          isA<DrawNow>(),
        );
        expect(
          pace.holdBack(now: Duration(microseconds: t + 3000)),
          const Duration(microseconds: refresh120 - 3000),
        );

        // Screen switches to 60 Hz (16667 us refreshes, no in-between refresh).
        const refresh60 = 16667;
        t += refresh120; // now at last due
        for (var i = 0; i < 4; i++) {
          final offered = Duration(microseconds: t + refresh60);
          final turn = pace.offer(offered, now: Duration(microseconds: t));
          expect(turn, isA<DrawNow>());
          expect((turn as DrawNow).due, offered);
          expect(
            pace.holdBack(now: Duration(microseconds: t + 3000)),
            Duration.zero,
            reason: '60 Hz frame $i must not hold back',
          );
          t += refresh60;
        }

        // Screen switches back to 120 Hz.
        expect(
          pace.offer(
            Duration(microseconds: t + refresh120),
            now: Duration(microseconds: t),
          ),
          isA<WaitForNext>(),
        );
        t += refresh120;
        expect(
          pace.offer(
            Duration(microseconds: t + refresh120),
            now: Duration(microseconds: t),
          ),
          isA<DrawNow>(),
        );
        expect(
          pace.holdBack(now: Duration(microseconds: t + 3000)),
          const Duration(microseconds: refresh120 - 3000),
        );
      },
    );
  });
}
