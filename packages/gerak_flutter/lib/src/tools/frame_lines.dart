import 'dart:convert';

/// The middle, slowest tenth, and slowest of a set of frame times, in ms.
final class FrameSpread {
  /// The middle value (50th percentile).
  final double median;

  /// The slowest tenth (90th percentile).
  final double p90;

  /// The slowest value (maximum).
  final double max;

  /// Creates a spread from its three numbers.
  const FrameSpread({
    required this.median,
    required this.p90,
    required this.max,
  });

  /// Computes the spread of [values], or all zeros when empty.
  factory FrameSpread.of(Iterable<double> values) {
    final sorted = values.toList()..sort();
    if (sorted.isEmpty) {
      return const FrameSpread(median: 0, p90: 0, max: 0);
    }
    return FrameSpread(
      median: sorted[sorted.length ~/ 2],
      p90: sorted[(sorted.length * 9) ~/ 10],
      max: sorted.last,
    );
  }

  /// Reads a spread from a JSON map with `p50`, `p90` and `max`.
  factory FrameSpread.fromJson(Map<String, Object?> json) => FrameSpread(
    median: (json['p50'] as num?)?.toDouble() ?? 0,
    p90: (json['p90'] as num?)?.toDouble() ?? 0,
    max: (json['max'] as num?)?.toDouble() ?? 0,
  );

  /// Encodes the spread with short keys.
  Map<String, Object?> toJson() => {
    'p50': roundMs(median),
    'p90': roundMs(p90),
    'max': roundMs(max),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FrameSpread &&
          other.median == median &&
          other.p90 == p90 &&
          other.max == max;

  @override
  int get hashCode => Object.hash(median, p90, max);

  @override
  String toString() => 'FrameSpread(median: $median, p90: $p90, max: $max)';
}

/// Summary of the middle of a stretch (10% to 90% of progress), read from JSON lines.
final class FrameMiddleData {
  /// How many frames fell in the middle.
  final int frameCount;

  /// The longest non-idle gap between frames in the middle, in ms.
  final double longestGap;

  /// The worst GPU time in the middle, in ms.
  final double worstGpu;

  /// Creates a middle summary.
  const FrameMiddleData({
    required this.frameCount,
    required this.longestGap,
    required this.worstGpu,
  });

  /// Reads a middle summary from a JSON map.
  factory FrameMiddleData.fromJson(Map<String, Object?> json) =>
      FrameMiddleData(
        frameCount: (json['frames'] as num?)?.toInt() ?? 0,
        longestGap: (json['gap'] as num?)?.toDouble() ?? 0,
        worstGpu: (json['gpu'] as num?)?.toDouble() ?? 0,
      );
}

/// One slow frame read back from a `FRAMES {...}` JSON line.
final class SlowFrameData {
  /// Place of this frame in the stretch.
  final int index;

  /// How far the stretch had got, from 0 to 1.
  final double progress;

  /// Time since the previous frame, in ms.
  final double since;

  /// Whether nobody had asked for this frame when the last one finished.
  final bool idle;

  /// How late the frame started after its vsync, in ms.
  final double wait;

  /// Time on the UI thread, in ms.
  final double ui;

  /// Time on the raster thread, in ms.
  final double gpu;

  /// Parts of [ui], or null when not recorded.
  final ({
    double tick,
    double build,
    double layout,
    double paint,
    double send,
    double post,
  })?
  parts;

  /// Notes recorded for this frame.
  final List<String> notes;

  /// Creates a slow-frame record.
  const SlowFrameData({
    required this.index,
    required this.progress,
    required this.since,
    required this.idle,
    required this.wait,
    required this.ui,
    required this.gpu,
    required this.parts,
    required this.notes,
  });

  /// Reads a slow-frame record from a JSON map.
  factory SlowFrameData.fromJson(Map<String, Object?> json) {
    final rawParts = json['parts'];
    final parts = rawParts is Map<String, Object?>
        ? (
            tick: (rawParts['tick'] as num?)?.toDouble() ?? 0,
            build: (rawParts['build'] as num?)?.toDouble() ?? 0,
            layout: (rawParts['layout'] as num?)?.toDouble() ?? 0,
            paint: (rawParts['paint'] as num?)?.toDouble() ?? 0,
            send: (rawParts['send'] as num?)?.toDouble() ?? 0,
            post: (rawParts['post'] as num?)?.toDouble() ?? 0,
          )
        : null;
    final rawNotes = json['notes'];
    final notes = rawNotes is List
        ? [for (final item in rawNotes) '$item']
        : const <String>[];
    return SlowFrameData(
      index: (json['i'] as num?)?.toInt() ?? 0,
      progress: (json['at'] as num?)?.toDouble() ?? 0,
      since: (json['since'] as num?)?.toDouble() ?? 0,
      idle: json['idle'] == true,
      wait: (json['wait'] as num?)?.toDouble() ?? 0,
      ui: (json['ui'] as num?)?.toDouble() ?? 0,
      gpu: (json['gpu'] as num?)?.toDouble() ?? 0,
      parts: parts,
      notes: notes,
    );
  }
}

/// One stretch's report read back from `FRAMES {...}` JSON lines.
final class FrameReportData {
  /// Name of the stretch.
  final String what;

  /// Total number of frames in the stretch.
  final int frameCount;

  /// Screen's time per frame, in ms.
  final double period;

  /// How many frames came late after the previous one.
  final int lateCount;

  /// How many frames were slow.
  final int slowCount;

  /// Average non-idle time per frame, in ms.
  final double averageFrame;

  /// Spread of non-idle gaps between frames, in ms.
  final FrameSpread gap;

  /// Spread of UI thread times, in ms.
  final FrameSpread ui;

  /// Spread of GPU (raster) times, in ms.
  final FrameSpread gpu;

  /// Summary of the middle (10% to 90%), or null when there was no progress.
  final FrameMiddleData? middle;

  /// Counter differences over the stretch.
  final Map<String, int> counters;

  /// Slow frames attached from follow-up `FRAMES {...}` lines.
  final List<SlowFrameData> slow;

  /// Creates a parsed frame report.
  const FrameReportData({
    required this.what,
    required this.frameCount,
    required this.period,
    required this.lateCount,
    required this.slowCount,
    required this.averageFrame,
    required this.gap,
    required this.ui,
    required this.gpu,
    required this.middle,
    required this.counters,
    required this.slow,
  });
}

/// Reads [FrameReportData] entries from log lines produced by `FrameLog.printJson`.
///
/// Lines may have a logcat prefix before `FRAMES `. Non-JSON or unrelated lines are ignored.
/// Follow-up slow-frame lines are attached to the most recent report with the same `what`.
List<FrameReportData> readFrameLines(Iterable<String> lines) {
  const marker = 'FRAMES ';
  final reports = <FrameReportData>[];
  final byWhat = <String, List<SlowFrameData>>{};

  for (final line in lines) {
    final pos = line.indexOf(marker);
    if (pos < 0) continue;
    final payload = line.substring(pos + marker.length).trimLeft();
    if (!payload.startsWith('{')) continue;

    final Object? decoded;
    try {
      decoded = jsonDecode(payload);
    } on FormatException {
      continue;
    }
    if (decoded is! Map<String, Object?>) continue;
    final what = decoded['what'];
    if (what is! String) continue;

    if (decoded.containsKey('frames')) {
      final slowList = <SlowFrameData>[];
      byWhat[what] = slowList;
      final rawMiddle = decoded['middle'];
      final rawCounters = decoded['counters'];
      reports.add(
        FrameReportData(
          what: what,
          frameCount: (decoded['frames'] as num?)?.toInt() ?? 0,
          period: (decoded['period'] as num?)?.toDouble() ?? 0,
          lateCount: (decoded['late'] as num?)?.toInt() ?? 0,
          slowCount: (decoded['slow'] as num?)?.toInt() ?? 0,
          averageFrame: (decoded['avg'] as num?)?.toDouble() ?? 0,
          gap: _spreadOf(decoded['gap']),
          ui: _spreadOf(decoded['ui']),
          gpu: _spreadOf(decoded['gpu']),
          middle: rawMiddle is Map<String, Object?>
              ? FrameMiddleData.fromJson(rawMiddle)
              : null,
          counters: rawCounters is Map<String, Object?>
              ? {
                  for (final entry in rawCounters.entries)
                    entry.key: (entry.value as num?)?.toInt() ?? 0,
                }
              : const {},
          slow: slowList,
        ),
      );
    } else if (decoded['slow'] case final List<Object?> items) {
      final target = byWhat[what];
      if (target == null) continue;
      for (final item in items) {
        if (item is Map<String, Object?>) {
          target.add(SlowFrameData.fromJson(item));
        }
      }
    }
  }

  return reports;
}

FrameSpread _spreadOf(Object? raw) => raw is Map<String, Object?>
    ? FrameSpread.fromJson(raw)
    : const FrameSpread(median: 0, p90: 0, max: 0);

/// [value] to two places, which is as much as a table needs.
double roundMs(double value) => (value * 100).round() / 100;
