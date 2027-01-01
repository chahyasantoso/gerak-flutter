import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/src/phone/phone_format.dart';
import 'package:gerak_flutter/src/phone/phone_runner.dart';
import 'package:gerak_flutter/src/phone/phone_summary.dart';
import 'package:gerak_flutter/src/phone/screen_summary.dart';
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

/// A start in which the step "swipe" showed pictures with [gaps] ms between them on a 120 Hz screen.
PhoneRunResult _showed(
  String way,
  int index,
  List<double> gaps, {
  List<FrameReportData> reports = const [],
}) {
  var at = 0.0;
  return PhoneRunResult(
    way: way,
    startIndex: index,
    outcome: RunFinished(
      reports: reports,
      shown: [
        ShownStep(
          name: 'swipe',
          refresh: const Duration(microseconds: 8333),
          times: [
            Duration.zero,
            for (final gap in gaps)
              Duration(microseconds: ((at += gap) * 1000).round()),
          ],
        ),
      ],
    ),
  );
}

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

    group('what the screen showed', () {
      const even = [16.7, 16.7, 16.6, 16.7];
      const uneven = [16.7, 8.3, 25.0, 33.3];

      PhoneSession session(List<double> base, List<double> other) =>
          PhoneSession(
            app: 'dev.gerak.shop',
            ways: const ['old', 'new'],
            fps: 60,
            runs: [
              for (var i = 0; i < 3; i += 1) ...[
                _showed('old', i, base),
                _showed('new', i, other),
              ],
            ],
          );

      test(
        'has a table of its own, and the hint when the app logs nothing',
        () {
          final text = formatSummary(
            summarizeSession(session(uneven, even)),
            showSlow: false,
          );
          expect(text, contains('What the screen showed (aim: 60 a second):'));
          expect(
            text,
            matches(RegExp(r'swipe +3 +15 +48\.0 +75% +50% +33\.3 ms')),
          );
          expect(
            text,
            matches(RegExp(r'swipe +3 +15 +60\.0 +0% +0% +16\.7 ms')),
          );
          expect(text, contains('No FRAMES lines'));
          expect(text, isNot(contains('no stretches')));
        },
      );

      test('is better with more pictures a second and fewer uneven ones', () {
        Map<String, ComparisonVerdict> verdicts(
          List<double> base,
          List<double> other,
        ) => {
          for (final c in summarizeSession(session(base, other)).comparisons)
            c.metric: c.verdict,
        };
        expect(verdicts(uneven, even), {
          'shown/s': ComparisonVerdict.better,
          'uneven': ComparisonVerdict.better,
        });
        expect(verdicts(even, uneven), {
          'shown/s': ComparisonVerdict.worse,
          'uneven': ComparisonVerdict.worse,
        });
        expect(
          formatSummary(
            summarizeSession(session(uneven, even)),
            showSlow: false,
          ),
          matches(RegExp(r'uneven +75% +0% +better')),
        );
      });

      test('stands beside what the app logged', () {
        final text = formatSummary(
          summarizeSession(
            PhoneSession(
              app: 'dev.gerak.shop',
              ways: const ['default'],
              runs: [
                _showed(
                  'default',
                  0,
                  even,
                  reports: [_report('open toy', avg: 16.7)],
                ),
              ],
            ),
          ),
          showSlow: false,
        );
        expect(text, contains('open toy'));
        expect(text, contains('(aim: a picture in each refresh)'));
      });

      test('says so when Android knew of no pictures', () {
        final text = formatSummary(
          summarizeSession(
            const PhoneSession(
              app: 'dev.gerak.shop',
              ways: ['default'],
              runs: [
                PhoneRunResult(
                  way: 'default',
                  startIndex: 0,
                  outcome: RunFinished(reports: [], noLayer: true),
                ),
              ],
            ),
          ),
          showSlow: false,
        );
        expect(
          text,
          contains('Android knew of no pictures of the app in 1 start'),
        );
      });

      test('goes into the JSON with its gaps', () {
        final runs = session(uneven, even).toJson()['runs']! as List<Object?>;
        final shown =
            ((runs.first! as Map<String, Object?>)['shown']! as List<Object?>)
                .single;
        expect(shown, {
          'step': 'swipe',
          'pictures': 5,
          'shown_per_second': 48.019,
          'uneven': 0.75,
          'held': 0.5,
          'longest': 33.3,
          'gaps': uneven,
        });
      });
    });
  });
}
