import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/src/phone/screen_summary.dart';

void main() {
  group('screen_summary', () {
    test('computes shown/s, uneven, held, and longest for hand-made times', () {
      // 120 Hz screen (refresh 8.333 ms), aiming for 60 fps (turn 16.667 ms).
      // Gaps: 16.7, 8.3, 25.0 -> 2/3 uneven (67%), 1/3 held (33%), longest 25.0.
      const step = ShownStep(
        name: 'open toy',
        refresh: Duration(microseconds: 8333),
        times: [
          Duration(microseconds: 0),
          Duration(microseconds: 16700),
          Duration(microseconds: 25000),
          Duration(microseconds: 50000),
        ],
      );

      final gaps = shownGapsMs(step.times);
      expect(gaps, [16.7, 8.3, 25.0]);

      final metrics = measureShownGaps(gaps, refresh: step.refresh, fps: 60);
      expect(metrics.shownPerSecond, closeTo(60.0, 0.1));
      expect(metrics.uneven, closeTo(2 / 3, 0.001));
      expect(metrics.held, closeTo(1 / 3, 0.001));
      expect(metrics.longestMs, closeTo(25.0, 0.01));
    });

    test('leaves out still stretches of 500 ms or more', () {
      final gaps = shownGapsMs(const [
        Duration(milliseconds: 0),
        Duration(milliseconds: 16),
        Duration(milliseconds: 516), // 500 ms still stretch -> left out
        Duration(milliseconds: 532),
        Duration(milliseconds: 1200), // 668 ms still stretch -> left out
      ]);
      expect(gaps, [16.0, 16.0]);
    });

    test('uses screen refresh rate when fps is omitted', () {
      // 120 Hz screen, no fps -> aim is 120 a second (turn 8.333 ms).
      final metrics = measureShownGaps(const [
        8.3,
        8.4,
        16.7,
      ], refresh: const Duration(microseconds: 8333));
      // 16.7 is > 4.167 ms away from 8.333 and > 1.4 * 8.333 (11.67 ms).
      expect(metrics.uneven, closeTo(1 / 3, 0.001));
      expect(metrics.held, closeTo(1 / 3, 0.001));
      expect(metrics.longestMs, closeTo(16.7, 0.01));
    });

    test('combines rounds in one start and aggregates across starts', () {
      final summary = summarizeShownSteps([
        // Start 1: two rounds of "open toy"
        const [
          ShownStep(
            name: 'open toy',
            refresh: Duration(microseconds: 8333),
            times: [Duration(milliseconds: 0), Duration(milliseconds: 17)],
          ),
          ShownStep(
            name: 'open toy',
            refresh: Duration(microseconds: 8333),
            times: [Duration(milliseconds: 2000), Duration(milliseconds: 2025)],
          ),
        ],
        // Start 2: one round of "open toy"
        const [
          ShownStep(
            name: 'open toy',
            refresh: Duration(microseconds: 8333),
            times: [
              Duration(milliseconds: 0),
              Duration(milliseconds: 17),
              Duration(milliseconds: 34),
            ],
          ),
        ],
        // Start 3: one round of "open toy" with a 35 ms spike
        const [
          ShownStep(
            name: 'open toy',
            refresh: Duration(microseconds: 8333),
            times: [Duration(milliseconds: 0), Duration(milliseconds: 35)],
          ),
        ],
      ], fps: 60);

      expect(summary, hasLength(1));
      final step = summary.single;
      expect(step.name, 'open toy');
      expect(step.starts, 3);
      expect(step.pictures, 9);
      // Start 1 uneven = 0.5, Start 2 uneven = 0.0, Start 3 uneven = 1.0 -> median 0.5.
      expect(step.uneven, closeTo(0.5, 0.001));
      // Longest across all starts is 35 ms.
      expect(step.longestMs, closeTo(35.0, 0.01));
    });
  });
}
