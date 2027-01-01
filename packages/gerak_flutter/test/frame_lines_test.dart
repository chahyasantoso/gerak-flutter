import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/tools/frame_lines.dart';

void main() {
  test('a slow frame with many notes still fits in a line', () {
    final report = FrameReport('open', [
      for (var i = 0; i < 3; i += 1)
        FrameNote()
          ..ui = 30
          ..notes.addAll([
            for (var n = 0; n < 40; n += 1)
              'note $n, which is rather a long one',
          ]),
    ]);
    final lines = report.jsonLines;
    expect(lines.map((line) => line.length), everyElement(lessThan(1000)));
    final slow = readFrameLines(lines).single.slow;
    expect(slow.map((frame) => frame.index), [0, 1, 2]);
    expect(slow.first.notes.first, 'note 0, which is rather a long one');
    expect(report.frames.first.notes, hasLength(40), reason: 'only the line');
  });

  test('round-trips FrameReport through jsonLines and readFrameLines', () {
    final frames = <FrameNote>[
      for (var i = 0; i < 40; i += 1)
        FrameNote()
          ..progress = i / 40
          ..since = i == 0 ? 0 : (i % 5 == 0 ? 25.4 : 8.33)
          ..wait = i % 5 == 0 ? 1.2 : 0.1
          ..ui = i % 5 == 0 ? 14.5 : 3.2
          ..held = i % 5 == 0 ? 3.2 : 0
          ..gpu = i % 5 == 0 ? 11.8 : 2.1
          ..notes.addAll([
            if (i % 5 == 0) 'note for frame $i with some details',
          ]),
    ];
    final report = FrameReport(
      'idle > ready',
      frames,
      counters: const {'3D pictures skipped': 4},
    );

    final lines = report.jsonLines;
    expect(lines.length, greaterThan(1), reason: 'slow frames on own lines');
    for (final line in lines) {
      expect(line, startsWith('FRAMES '));
      expect(
        line.length,
        lessThanOrEqualTo(1000),
        reason: 'Android cuts logcat lines around 1000 chars',
      );
    }

    // Also handle adb logcat prefixes and non-JSON FRAMES lines.
    final withLogcat = [
      '01-01 12:00:00.000  1234  5678 I flutter : FRAMES plain text line',
      for (final line in lines)
        '01-01 12:00:00.001  1234  5678 I flutter : $line',
    ];
    final parsed = readFrameLines(withLogcat);
    expect(parsed, hasLength(1));

    final got = parsed.single;
    expect(got.what, report.what);
    expect(got.frameCount, report.frames.length);
    expect(got.period, closeTo(report.period, 0.01));
    expect(got.lateCount, report.lateCount);
    expect(got.slowCount, report.slow.length);
    expect(got.averageFrame, closeTo(report.averageFrame, 0.01));
    expect(got.gap.median, closeTo(report.gap.median, 0.01));
    expect(got.gap.p90, closeTo(report.gap.p90, 0.01));
    expect(got.gap.max, closeTo(report.gap.max, 0.01));
    expect(got.ui.median, closeTo(report.ui.median, 0.01));
    expect(got.ui.p90, closeTo(report.ui.p90, 0.01));
    expect(got.ui.max, closeTo(report.ui.max, 0.01));
    expect(got.gpu.median, closeTo(report.gpu.median, 0.01));
    expect(got.gpu.p90, closeTo(report.gpu.p90, 0.01));
    expect(got.gpu.max, closeTo(report.gpu.max, 0.01));
    expect(got.counters, report.counters);
    expect(got.slow, hasLength(report.slow.length));
    expect(got.slow.first.index, report.slow.first.$1);
    expect(got.slow.first.ui, closeTo(report.slow.first.$2.ui, 0.01));
    expect(got.slow.first.notes, report.slow.first.$2.notes);
  });
}
