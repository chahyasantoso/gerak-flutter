import 'dart:math' as math;

import 'median.dart';

/// The pictures that the screen showed during one named step.
final class ShownStep {
  /// Name of the step in the script.
  final String name;

  /// Screen refresh period.
  final Duration refresh;

  /// When each picture came on the screen, from the last one before the touch on.
  final List<Duration> times;

  /// Creates what one step showed.
  const ShownStep({
    required this.name,
    required this.refresh,
    required this.times,
  });

  /// Encodes this step as JSON for `--json`, for an app that aims for [fps] pictures a second.
  Map<String, Object?> toJson({double? fps}) {
    final gaps = shownGapsMs(times);
    return {
      'step': name,
      'pictures': times.length,
      ...measureShownGaps(gaps, refresh: refresh, fps: fps).toJson(),
      'gaps': [for (final gap in gaps) _rounded(gap)],
    };
  }
}

/// How evenly pictures followed each other on the screen.
final class ShownNumbers {
  /// Pictures a second.
  final double shownPerSecond;

  /// Share of pictures (0 to 1) that stayed clearly shorter or longer than their turn.
  final double uneven;

  /// Share of pictures (0 to 1) that stayed clearly longer than their turn.
  final double held;

  /// The longest that a picture stayed, in ms.
  final double longestMs;

  /// Creates the numbers of one stretch of pictures.
  const ShownNumbers({
    required this.shownPerSecond,
    required this.uneven,
    required this.held,
    required this.longestMs,
  });

  /// Encodes the numbers as JSON for `--json`.
  Map<String, Object?> toJson() => {
    'shown_per_second': _rounded(shownPerSecond),
    'uneven': _rounded(uneven),
    'held': _rounded(held),
    'longest': _rounded(longestMs),
  };
}

double _rounded(double value) => (value * 1000).round() / 1000;

/// The numbers of one step over all starts of a way.
final class ShownStepSummary {
  /// Name of the step in the script.
  final String name;

  /// How many pictures were shown over all starts.
  final int pictures;

  /// The numbers of each start that showed the step.
  final List<ShownNumbers> byStart;

  /// Creates a summary of one step.
  const ShownStepSummary({
    required this.name,
    required this.pictures,
    required this.byStart,
  });

  /// How many starts showed the step.
  int get starts => byStart.length;

  /// Pictures a second, the median of the starts.
  double get shownPerSecond =>
      median([for (final start in byStart) start.shownPerSecond]);

  /// Share of uneven pictures, the median of the starts.
  double get uneven => median([for (final start in byStart) start.uneven]);

  /// Share of pictures that were held, the median of the starts.
  double get held => median([for (final start in byStart) start.held]);

  /// The longest that a picture stayed in any start, in ms.
  double get longestMs =>
      byStart.map((start) => start.longestMs).reduce(math.max);
}

/// From this gap on, in ms, nothing was there to draw: the app stood still.
const _stillMs = 500.0;

/// The time in ms from each picture in [times] to the next one, without those in which the app stood
/// still.
List<double> shownGapsMs(List<Duration> times) => [
  for (var i = 1; i < times.length; i += 1)
    if ((times[i] - times[i - 1]).inMicroseconds / 1000 case final gap
        when gap < _stillMs)
      gap,
];

/// What [gaps], in ms, say of an app that aims for [fps] pictures a second, or else for one in each
/// [refresh] of the screen.
ShownNumbers measureShownGaps(
  List<double> gaps, {
  required Duration refresh,
  double? fps,
}) {
  if (gaps.isEmpty) {
    return const ShownNumbers(
      shownPerSecond: 0,
      uneven: 0,
      held: 0,
      longestMs: 0,
    );
  }
  final turn = fps == null ? refresh.inMicroseconds / 1000 : 1000 / fps;
  double share(bool Function(double gap) test) =>
      gaps.where(test).length / gaps.length;
  return ShownNumbers(
    shownPerSecond: 1000 * gaps.length / gaps.reduce((a, b) => a + b),
    // A picture comes with a refresh of the screen, so it is off by a whole one or not at all.
    uneven: share((gap) => (gap - turn).abs() > turn / 4),
    held: share((gap) => gap > turn * 1.4),
    longestMs: gaps.reduce(math.max),
  );
}

/// Sums up the steps of each start in [starts], by name, in the order in which they first came.
List<ShownStepSummary> summarizeShownSteps(
  List<List<ShownStep>> starts, {
  double? fps,
}) {
  final pictures = <String, int>{};
  final byStart = <String, List<ShownNumbers>>{};
  for (final steps in starts) {
    final gaps = <String, List<double>>{};
    for (final step in steps) {
      pictures[step.name] = (pictures[step.name] ?? 0) + step.times.length;
      (gaps[step.name] ??= []).addAll(shownGapsMs(step.times));
    }
    for (final MapEntry(key: name, value: all) in gaps.entries) {
      (byStart[name] ??= []).add(
        measureShownGaps(
          all,
          refresh: steps.firstWhere((step) => step.name == name).refresh,
          fps: fps,
        ),
      );
    }
  }
  return [
    for (final MapEntry(key: name, value: numbers) in byStart.entries)
      ShownStepSummary(name: name, pictures: pictures[name]!, byStart: numbers),
  ];
}
