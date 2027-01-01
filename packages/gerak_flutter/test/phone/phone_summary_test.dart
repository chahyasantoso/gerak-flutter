import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/src/phone/phone_format.dart';
import 'package:gerak_flutter/src/phone/phone_runner.dart';
import 'package:gerak_flutter/src/phone/phone_summary.dart';
import 'package:gerak_flutter/src/tools/frame_lines.dart';

FrameReportData _report(
  String what, {
  required double avg,
  double uiP50 = 4.0,
  double gpuP50 = 8.0,
  int frames = 30,
  int lateCount = 1,
  Map<String, int> counters = const {},
  List<SlowFrameData> slow = const [],
}) => FrameReportData(
  what: what,
  frameCount: frames,
  period: 16.67,
  lateCount: lateCount,
  slowCount: slow.length,
  averageFrame: avg,
  gap: FrameSpread(median: avg, p90: avg + 2, max: avg + 5),
  ui: FrameSpread(median: uiP50, p90: uiP50 + 2, max: uiP50 + 5),
  gpu: FrameSpread(median: gpuP50, p90: gpuP50 + 4, max: gpuP50 + 10),
  middle: null,
  counters: counters,
  slow: slow,
);

PhoneRunResult _finished(String way, int index, FrameReportData report) =>
    PhoneRunResult(
      way: way,
      startIndex: index,
      outcome: RunFinished(reports: [report]),
    );

void main() {
  group('summarizeSession & format', () {
    test('reports tooFewStarts when either side has fewer than 3 starts', () {
      final session = PhoneSession(
        app: 'dev.gerak.shop',
        ways: const ['base', 'faster'],
        runs: [
          _finished('base', 0, _report('open toy', avg: 20.0)),
          _finished('base', 1, _report('open toy', avg: 21.0)),
          _finished('faster', 0, _report('open toy', avg: 16.7)),
          _finished('faster', 1, _report('open toy', avg: 16.8)),
        ],
      );

      final summary = summarizeSession(session);
      expect(summary.comparisons, hasLength(3));
      expect(
        summary.comparisons.every(
          (c) => c.verdict == ComparisonVerdict.tooFewStarts,
        ),
        isTrue,
      );
      final text = formatSummary(summary, showSlow: false);
      expect(text, contains('too few starts'));
    });

    test('compares avg, ui, and gpu separately with >= 3 starts each', () {
      final session = PhoneSession(
        app: 'dev.gerak.shop',
        ways: const ['base', 'half gpu'],
        runs: [
          _finished(
            'base',
            0,
            _report(
              'open toy',
              avg: 16.7,
              uiP50: 4.0,
              gpuP50: 12.0,
              counters: {'layers': 6},
            ),
          ),
          _finished(
            'base',
            1,
            _report(
              'open toy',
              avg: 16.8,
              uiP50: 4.2,
              gpuP50: 13.0,
              counters: {'layers': 6},
            ),
          ),
          _finished(
            'base',
            2,
            _report(
              'open toy',
              avg: 16.7,
              uiP50: 4.1,
              gpuP50: 12.5,
              counters: {'layers': 6},
            ),
          ),
          _finished(
            'half gpu',
            0,
            _report(
              'open toy',
              avg: 16.7,
              uiP50: 4.1,
              gpuP50: 6.0,
              counters: {'layers': 0},
            ),
          ),
          _finished(
            'half gpu',
            1,
            _report(
              'open toy',
              avg: 16.8,
              uiP50: 4.0,
              gpuP50: 6.2,
              counters: {'layers': 0},
            ),
          ),
          _finished(
            'half gpu',
            2,
            _report(
              'open toy',
              avg: 16.7,
              uiP50: 4.2,
              gpuP50: 6.1,
              counters: {'layers': 0},
            ),
          ),
        ],
      );

      final summary = summarizeSession(session);
      expect(summary.ways.first.stretches.single.counterShares['layers'], 0.2);

      final byMetric = {
        for (final c in summary.comparisons) c.metric: c.verdict,
      };
      expect(byMetric['avg frame'], ComparisonVerdict.unclear);
      expect(byMetric['median ui'], ComparisonVerdict.unclear);
      expect(byMetric['median gpu'], ComparisonVerdict.better);

      final text = formatSummary(summary, showSlow: false);
      expect(text, contains('avg frame'));
      expect(text, contains('median ui'));
      expect(text, contains('median gpu'));
      expect(text, contains('better'));
      expect(text, contains('no clear difference'));
      expect(
        text,
        contains('every run of one way beats every run of the other'),
      );
    });

    test('prints stop reason when another app came in front', () {
      final session = PhoneSession(
        app: 'dev.gerak.shop',
        ways: const ['default'],
        runs: [
          _finished('default', 0, _report('open toy', avg: 17.0)),
          const PhoneRunResult(
            way: 'default',
            startIndex: 1,
            outcome: RunLeftApp('com.android.launcher'),
          ),
        ],
      );
      final text = formatSummary(summarizeSession(session), showSlow: false);
      expect(text, contains('Stopped early: another app came in front'));
      expect(text, contains('com.android.launcher'));
      expect(text, contains('open toy'));
    });

    test('prints slow frame table when requested', () {
      final session = PhoneSession(
        app: 'dev.gerak.shop',
        ways: const ['default'],
        runs: [
          _finished(
            'default',
            0,
            _report(
              'open toy',
              avg: 18.0,
              slow: const [
                SlowFrameData(
                  index: 4,
                  progress: 0.25,
                  since: 33.4,
                  idle: false,
                  wait: 1.0,
                  ui: 19.2,
                  gpu: 8.5,
                  parts: (
                    tick: 1.0,
                    build: 12.0,
                    layout: 3.0,
                    paint: 2.0,
                    send: 0.8,
                    post: 0.4,
                  ),
                  notes: ['garbage collected'],
                ),
              ],
            ),
          ),
        ],
      );
      final text = formatSummary(summarizeSession(session), showSlow: true);
      expect(text, contains('Slow frames'));
      expect(text, contains('build 12.0'));
      expect(text, contains('garbage collected'));
    });
  });
}
