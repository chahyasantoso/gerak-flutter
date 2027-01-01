import '../tools/frame_lines.dart';
import 'phone_runner.dart';
import 'phone_summary.dart';
import 'screen_summary.dart';

/// Formats a [SessionSummary] into aligned text tables.
String formatSummary(SessionSummary summary, {required bool showSlow}) {
  final out = StringBuffer();

  if (summary.stopReason case final reason?) {
    switch (reason) {
      case RunLeftApp(:final foreground):
        out.writeln('Stopped early: another app came in front ($foreground).');
      case RunDndOff():
        out.writeln('Stopped early: Do Not Disturb was switched off.');
      case RunCancelled():
        out.writeln('Stopped early: cancelled.');
      case RunFinished():
        break;
    }
    out.writeln();
  }

  if (summary.errors.isNotEmpty) {
    out.writeln('App errors in log:');
    for (final line in summary.errors.take(10)) {
      out.writeln('  $line');
    }
    if (summary.errors.length > 10) {
      out.writeln('  ... and ${summary.errors.length - 10} more');
    }
    out.writeln();
  }

  if (!summary.hasReports) {
    out.writeln('No FRAMES lines found in the log.');
    out.writeln(
      'To log frame reports, add FrameLog(onReport: FrameLog.printJson) '
      'and run a profile or release build.',
    );
    if (!summary.measuresScreen) return out.toString().trimRight();
    out.writeln();
  }

  for (var i = 0; i < summary.ways.length; i += 1) {
    final way = summary.ways[i];
    if (i > 0) out.writeln();
    if (summary.ways.length > 1 || way.incompleteStarts > 0) {
      final incomplete = way.incompleteStarts > 0
          ? ', ${way.incompleteStarts} incomplete'
          : '';
      out.writeln('${way.name} (${way.validStarts} starts$incomplete):');
    }
    if (summary.hasReports) out.writeln(_formatWayTable(way));
    if (summary.measuresScreen) {
      if (summary.hasReports) out.writeln();
      out.writeln(_formatShownTable(way, summary.fps));
    }
  }

  if (summary.comparisons.isNotEmpty) {
    final baseName = summary.ways.first.name;
    out.writeln();
    out.writeln('Comparison with "$baseName":');
    final rows = <List<String>>[
      ['way', 'stretch', 'metric', baseName, 'this way', 'verdict'],
      for (final c in summary.comparisons)
        [
          c.way,
          c.what,
          c.metric,
          _valueText(c.baseValue, c.unit),
          _valueText(c.wayValue, c.unit),
          switch (c.verdict) {
            ComparisonVerdict.better => 'better',
            ComparisonVerdict.worse => 'worse',
            ComparisonVerdict.unclear => 'no clear difference',
            ComparisonVerdict.tooFewStarts => 'too few starts',
          },
        ],
    ];
    out.writeln(_alignTable(rows, rightAlign: {3, 4}));
    out.writeln(
      'Rule: a stretch is better or worse only when every run of one way '
      'beats every run of the other (with at least 3 complete starts each).',
    );
  }

  if (showSlow) {
    final slowRows = <List<String>>[
      if (summary.ways.length > 1)
        ['way', 'stretch', 'at', 'since', 'ui', 'gpu', 'busy with']
      else
        ['stretch', 'at', 'since', 'ui', 'gpu', 'busy with'],
    ];
    for (final way in summary.ways) {
      for (final stretch in way.stretches) {
        for (final frame in stretch.slowFrames) {
          slowRows.add([
            if (summary.ways.length > 1) way.name,
            stretch.what,
            frame.progress.toStringAsFixed(2),
            frame.since.toStringAsFixed(1),
            frame.ui.toStringAsFixed(1),
            frame.gpu.toStringAsFixed(1),
            _busyWith(frame),
          ]);
        }
      }
    }
    out.writeln();
    out.writeln('Slow frames:');
    if (slowRows.length == 1) {
      out.writeln('  none');
    } else {
      final right = summary.ways.length > 1 ? {2, 3, 4, 5} : {1, 2, 3, 4};
      out.writeln(_alignTable(slowRows, rightAlign: right));
    }
  }

  return out.toString().trimRight();
}

String _formatWayTable(WaySummary way) {
  if (way.stretches.isEmpty) return '  (no stretches)';
  final headers = [
    'stretch',
    'runs',
    'frames',
    'period',
    'avg',
    'late%',
    'gap (p50/p90/max)',
    'ui (p50/p90/max)',
    'gpu (p50/p90/max)',
    for (final c in way.counterNames) '$c/f',
  ];
  final rows = <List<String>>[
    headers,
    for (final s in way.stretches)
      [
        s.what,
        '${s.count}',
        '${s.frames}',
        s.period.toStringAsFixed(1),
        s.averageFrame.toStringAsFixed(1),
        '${(s.lateShare * 100).toStringAsFixed(1)}%',
        _spreadText(s.gap),
        _spreadText(s.ui),
        _spreadText(s.gpu),
        for (final c in way.counterNames)
          (s.counterShares[c] ?? 0).toStringAsFixed(2),
      ],
  ];
  final rightAlign = {for (var i = 1; i < headers.length; i += 1) i};
  return _alignTable(rows, rightAlign: rightAlign);
}

String _formatShownTable(WaySummary way, double? fps) {
  final aim = fps == null
      ? 'a picture in each refresh'
      : '${fps.toStringAsFixed(fps == fps.roundToDouble() ? 0 : 1)} a second';
  return [
    'What the screen showed (aim: $aim):',
    if (way.shown.isNotEmpty) _alignShown(way.shown),
    if (way.startsWithoutLayer > 0)
      '  Android knew of no pictures of the app in ${way.startsWithoutLayer} '
          '${way.startsWithoutLayer == 1 ? 'start' : 'starts'}: they are not in the table.',
  ].join('\n');
}

String _alignShown(List<ShownStepSummary> steps) => _alignTable(
  [
    ['step', 'starts', 'pictures', 'shown/s', 'uneven', 'held', 'longest'],
    for (final step in steps)
      [
        step.name,
        '${step.starts}',
        '${step.pictures}',
        _valueText(step.shownPerSecond, ComparisonUnit.perSecond),
        _valueText(step.uneven, ComparisonUnit.share),
        _valueText(step.held, ComparisonUnit.share),
        _valueText(step.longestMs, ComparisonUnit.ms),
      ],
  ],
  rightAlign: {1, 2, 3, 4, 5, 6},
);

String _valueText(double value, ComparisonUnit unit) => switch (unit) {
  ComparisonUnit.ms => '${value.toStringAsFixed(1)} ms',
  ComparisonUnit.perSecond => value.toStringAsFixed(1),
  ComparisonUnit.share => '${(value * 100).toStringAsFixed(0)}%',
};

String _spreadText(FrameSpread s) =>
    '${s.median.toStringAsFixed(1)}/${s.p90.toStringAsFixed(1)}/${s.max.toStringAsFixed(1)}';

String _busyWith(SlowFrameData frame) {
  final pieces = <String>[];
  final parts = frame.parts;
  if (parts != null) {
    final named = [
      ('tick', parts.tick),
      ('build', parts.build),
      ('layout', parts.layout),
      ('paint', parts.paint),
      ('send', parts.send),
      ('post', parts.post),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final top = named.first;
    if (top.$2 > 0) {
      pieces.add('${top.$1} ${top.$2.toStringAsFixed(1)} ms');
    }
  }
  if (frame.notes.isNotEmpty) {
    pieces.add(frame.notes.join('; '));
  }
  return pieces.isEmpty ? '-' : pieces.join(' | ');
}

String _alignTable(List<List<String>> rows, {Set<int> rightAlign = const {}}) {
  final colCount = rows.first.length;
  final widths = List<int>.filled(colCount, 0);
  for (final row in rows) {
    for (var c = 0; c < colCount; c += 1) {
      if (row[c].length > widths[c]) widths[c] = row[c].length;
    }
  }
  final lines = <String>[];
  for (var r = 0; r < rows.length; r += 1) {
    final row = rows[r];
    final cells = <String>[];
    for (var c = 0; c < colCount; c += 1) {
      final cell = row[c];
      cells.add(
        rightAlign.contains(c)
            ? cell.padLeft(widths[c])
            : cell.padRight(widths[c]),
      );
    }
    lines.add(cells.join('  ').trimRight());
    if (r == 0) {
      lines.add([for (final w in widths) '-' * w].join('  '));
    }
  }
  return lines.join('\n');
}
