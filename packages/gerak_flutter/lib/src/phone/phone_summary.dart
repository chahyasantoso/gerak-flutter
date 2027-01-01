import 'dart:math' as math;

import '../tools/frame_lines.dart';
import 'median.dart';
import 'phone_runner.dart';
import 'screen_summary.dart';

/// Aggregated numbers for one stretch across all valid starts of a way.
final class StretchSummary {
  /// Stretch name (`FrameReportData.what`).
  final String what;

  /// How many times this stretch was reported across all starts.
  final int count;

  /// Total frames across all occurrences.
  final int frames;

  /// Median screen frame period, in ms.
  final double period;

  /// Frame-weighted average frame time, in ms.
  final double averageFrame;

  /// Share of late frames (0 to 1).
  final double lateShare;

  /// Aggregated gap spread (median of p50, median of p90, max of max), in ms.
  final FrameSpread gap;

  /// Aggregated UI thread spread, in ms.
  final FrameSpread ui;

  /// Aggregated GPU (raster) spread, in ms.
  final FrameSpread gpu;

  /// Each counter divided by [frames].
  final Map<String, double> counterShares;

  /// All slow frames collected for this stretch.
  final List<SlowFrameData> slowFrames;

  /// Creates a stretch summary.
  const StretchSummary({
    required this.what,
    required this.count,
    required this.frames,
    required this.period,
    required this.averageFrame,
    required this.lateShare,
    required this.gap,
    required this.ui,
    required this.gpu,
    required this.counterShares,
    required this.slowFrames,
  });
}

/// Summary of one way across all its complete starts.
final class WaySummary {
  /// Name of the way.
  final String name;

  /// Number of complete starts.
  final int validStarts;

  /// Number of incomplete starts (left app, DND off, or cancelled).
  final int incompleteStarts;

  /// Stretches in first-seen order.
  final List<StretchSummary> stretches;

  /// All counter names seen in this way, in order.
  final List<String> counterNames;

  /// What the screen showed in each named step, in first-seen order.
  final List<ShownStepSummary> shown;

  /// Number of complete starts whose named steps could not be measured on the screen.
  final int startsWithoutLayer;

  /// Creates a way summary.
  const WaySummary({
    required this.name,
    required this.validStarts,
    required this.incompleteStarts,
    required this.stretches,
    required this.counterNames,
    this.shown = const [],
    this.startsWithoutLayer = 0,
  });
}

/// Outcome of comparing one way against the first way on one metric of a stretch.
enum ComparisonVerdict {
  /// Every run of this way beat every run of the first way.
  better,

  /// Every run of the first way beat every run of this way.
  worse,

  /// Runs overlapped.
  unclear,

  /// Fewer than 3 complete starts on either side.
  tooFewStarts,
}

/// What the values of a comparison are counted in.
enum ComparisonUnit {
  /// Milliseconds: less is better.
  ms,

  /// Pictures a second: more is better.
  perSecond,

  /// A share from 0 to 1: less is better.
  share,
}

/// Comparison of one metric of one stretch or step between the first way and another way.
final class StretchComparison {
  /// Name of the way being compared against the first way.
  final String way;

  /// Name of the stretch or the step.
  final String what;

  /// Metric being compared (`avg frame`, `median ui` or `median gpu` of a stretch, `shown/s` or
  /// `uneven` of a step).
  final String metric;

  /// What [baseValue] and [wayValue] are counted in.
  final ComparisonUnit unit;

  /// Summary value of the first way.
  final double baseValue;

  /// Summary value of [way].
  final double wayValue;

  /// Verdict from comparing all starts of both ways.
  final ComparisonVerdict verdict;

  /// Creates a comparison row.
  const StretchComparison({
    required this.way,
    required this.what,
    required this.metric,
    this.unit = ComparisonUnit.ms,
    required this.baseValue,
    required this.wayValue,
    required this.verdict,
  });
}

/// Full summary of a [PhoneSession].
final class SessionSummary {
  /// Summaries per way, in order.
  final List<WaySummary> ways;

  /// Comparisons of each way after the first against the first.
  final List<StretchComparison> comparisons;

  /// App error lines collected across all finished runs.
  final List<String> errors;

  /// Why the session stopped early, or null if all starts ran.
  final RunOutcome? stopReason;

  /// How many pictures a second the app aims for, or null for one in each refresh of the screen.
  final double? fps;

  /// Whether the script has steps to measure on the screen.
  bool get measuresScreen =>
      ways.any((w) => w.shown.isNotEmpty || w.startsWithoutLayer > 0);

  /// Whether any `FRAMES {...}` report was found across all runs.
  bool get hasReports => ways.any((w) => w.stretches.isNotEmpty);

  /// Creates a session summary.
  const SessionSummary({
    required this.ways,
    required this.comparisons,
    required this.errors,
    this.stopReason,
    this.fps,
  });
}

typedef _RunMetrics = ({double avg, double ui, double gpu});

/// Summarizes a [PhoneSession] into per-way tables and comparisons.
SessionSummary summarizeSession(PhoneSession session) {
  final waySummaries = <WaySummary>[];
  // way -> what -> list of per-run metrics
  final perRun = <String, Map<String, List<_RunMetrics>>>{};
  final errors = <String>[];

  for (final run in session.runs) {
    if (run.outcome case RunFinished(errors: final runErrors)) {
      errors.addAll(runErrors);
    }
  }

  for (final wayName in session.ways) {
    final wayRuns = [
      for (final run in session.runs)
        if (run.way == wayName) run,
    ];
    final finishedRuns = [
      for (final run in wayRuns)
        if (run.outcome is RunFinished) run.outcome as RunFinished,
    ];
    final incompleteCount = wayRuns.length - finishedRuns.length;

    final byWhat = <String, List<FrameReportData>>{};
    final counterNames = <String>[];
    final seenCounters = <String>{};
    final runMetrics = perRun[wayName] = <String, List<_RunMetrics>>{};

    for (final finished in finishedRuns) {
      final runByWhat = <String, List<FrameReportData>>{};
      for (final report in finished.reports) {
        (byWhat[report.what] ??= []).add(report);
        (runByWhat[report.what] ??= []).add(report);
        for (final key in report.counters.keys) {
          if (seenCounters.add(key)) counterNames.add(key);
        }
      }
      for (final entry in runByWhat.entries) {
        (runMetrics[entry.key] ??= []).add((
          avg: _weightedAvg(entry.value),
          ui: median([for (final r in entry.value) r.ui.median]),
          gpu: median([for (final r in entry.value) r.gpu.median]),
        ));
      }
    }

    final stretches = <StretchSummary>[
      for (final entry in byWhat.entries)
        _summarizeStretch(entry.key, entry.value),
    ];

    waySummaries.add(
      WaySummary(
        name: wayName,
        validStarts: finishedRuns.length,
        incompleteStarts: incompleteCount,
        stretches: stretches,
        counterNames: counterNames,
        shown: summarizeShownSteps([
          for (final finished in finishedRuns) finished.shown,
        ], fps: session.fps),
        startsWithoutLayer: finishedRuns.where((run) => run.noLayer).length,
      ),
    );
  }

  final comparisons = <StretchComparison>[];
  if (waySummaries.length >= 2) {
    final base = waySummaries.first;
    final baseRunsByWhat = perRun[base.name] ?? const {};
    for (final other in waySummaries.skip(1)) {
      final otherRunsByWhat = perRun[other.name] ?? const {};
      final otherByWhat = {for (final s in other.stretches) s.what: s};
      for (final baseStretch in base.stretches) {
        final otherStretch = otherByWhat[baseStretch.what];
        if (otherStretch == null) continue;
        final bRuns = baseRunsByWhat[baseStretch.what] ?? const [];
        final oRuns = otherRunsByWhat[baseStretch.what] ?? const [];
        comparisons.addAll([
          StretchComparison(
            way: other.name,
            what: baseStretch.what,
            metric: 'avg frame',
            baseValue: baseStretch.averageFrame,
            wayValue: otherStretch.averageFrame,
            verdict: _compareRuns(
              [for (final r in bRuns) r.avg],
              [for (final r in oRuns) r.avg],
            ),
          ),
          StretchComparison(
            way: other.name,
            what: baseStretch.what,
            metric: 'median ui',
            baseValue: baseStretch.ui.median,
            wayValue: otherStretch.ui.median,
            verdict: _compareRuns(
              [for (final r in bRuns) r.ui],
              [for (final r in oRuns) r.ui],
            ),
          ),
          StretchComparison(
            way: other.name,
            what: baseStretch.what,
            metric: 'median gpu',
            baseValue: baseStretch.gpu.median,
            wayValue: otherStretch.gpu.median,
            verdict: _compareRuns(
              [for (final r in bRuns) r.gpu],
              [for (final r in oRuns) r.gpu],
            ),
          ),
        ]);
      }
      comparisons.addAll(_compareShown(base, other));
    }
  }

  return SessionSummary(
    ways: waySummaries,
    comparisons: comparisons,
    errors: errors,
    stopReason: session.stopReason,
    fps: session.fps,
  );
}

/// Compares what the screen showed in the steps that both ways have.
Iterable<StretchComparison> _compareShown(
  WaySummary base,
  WaySummary other,
) sync* {
  final otherByName = {for (final step in other.shown) step.name: step};
  for (final step in base.shown) {
    final otherStep = otherByName[step.name];
    if (otherStep == null) continue;
    yield StretchComparison(
      way: other.name,
      what: step.name,
      metric: 'shown/s',
      unit: ComparisonUnit.perSecond,
      baseValue: step.shownPerSecond,
      wayValue: otherStep.shownPerSecond,
      // The other way round, as more is better.
      verdict: _compareRuns(
        [for (final start in step.byStart) -start.shownPerSecond],
        [for (final start in otherStep.byStart) -start.shownPerSecond],
      ),
    );
    yield StretchComparison(
      way: other.name,
      what: step.name,
      metric: 'uneven',
      unit: ComparisonUnit.share,
      baseValue: step.uneven,
      wayValue: otherStep.uneven,
      verdict: _compareRuns(
        [for (final start in step.byStart) start.uneven],
        [for (final start in otherStep.byStart) start.uneven],
      ),
    );
  }
}

StretchSummary _summarizeStretch(String what, List<FrameReportData> reports) {
  var totalFrames = 0;
  var totalLate = 0;
  final counterTotals = <String, int>{};
  final slow = <SlowFrameData>[];

  for (final r in reports) {
    totalFrames += r.frameCount;
    totalLate += r.lateCount;
    for (final entry in r.counters.entries) {
      counterTotals[entry.key] = (counterTotals[entry.key] ?? 0) + entry.value;
    }
    slow.addAll(r.slow);
  }

  return StretchSummary(
    what: what,
    count: reports.length,
    frames: totalFrames,
    period: median([for (final r in reports) r.period]),
    averageFrame: _weightedAvg(reports),
    lateShare: totalFrames == 0 ? 0 : totalLate / totalFrames,
    gap: _combineSpread([for (final r in reports) r.gap]),
    ui: _combineSpread([for (final r in reports) r.ui]),
    gpu: _combineSpread([for (final r in reports) r.gpu]),
    counterShares: {
      for (final entry in counterTotals.entries)
        entry.key: totalFrames == 0 ? 0 : entry.value / totalFrames,
    },
    slowFrames: slow,
  );
}

double _weightedAvg(List<FrameReportData> reports) {
  var sum = 0.0;
  var weight = 0;
  for (final r in reports) {
    final w = math.max(1, r.frameCount);
    sum += r.averageFrame * w;
    weight += w;
  }
  return weight == 0 ? 0 : sum / weight;
}

FrameSpread _combineSpread(List<FrameSpread> spreads) {
  if (spreads.isEmpty) {
    return const FrameSpread(median: 0, p90: 0, max: 0);
  }
  return FrameSpread(
    median: median([for (final s in spreads) s.median]),
    p90: median([for (final s in spreads) s.p90]),
    max: spreads.map((s) => s.max).reduce(math.max),
  );
}

ComparisonVerdict _compareRuns(List<double> baseRuns, List<double> otherRuns) {
  if (baseRuns.length < 3 || otherRuns.length < 3) {
    return ComparisonVerdict.tooFewStarts;
  }
  final baseMin = baseRuns.reduce(math.min);
  final baseMax = baseRuns.reduce(math.max);
  final otherMin = otherRuns.reduce(math.min);
  final otherMax = otherRuns.reduce(math.max);
  if (otherMax < baseMin) return ComparisonVerdict.better;
  if (otherMin > baseMax) return ComparisonVerdict.worse;
  return ComparisonVerdict.unclear;
}
