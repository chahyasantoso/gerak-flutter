import 'dart:math' as math;

import 'package:gerak/gerak.dart' show Pose;
import 'package:gerak/tools.dart' show JumpStep, formatNumber, jumpsIn;

/// What one frame showed of a node. Not exported.
base class Shown {
  /// The frame's number, and its time in ms.
  final int frame;
  final double time;

  /// The pose as it was drawn. An `opacity` and an `inView` in it tell whether anyone sees it.
  final Pose drawn;

  /// How many cuts there were by then: what lies across one is meant to be somewhere else.
  final int cuts;

  const Shown(this.frame, this.time, this.drawn, this.cuts);
}

/// [samples] cut into runs of neighbouring frames with no cut between them.
List<List<S>> unbrokenRuns<S extends Shown>(List<S> samples) {
  final runs = <List<S>>[];
  for (final sample in samples) {
    final last = runs.lastOrNull?.last;
    if (last == null ||
        last.frame != sample.frame - 1 ||
        last.cuts != sample.cuts) {
      runs.add([sample]);
    } else {
      runs.last.add(sample);
    }
  }
  return runs;
}

/// One thing of a pose that may not leap from a frame to the next, and how a report tells of it.
typedef Leap = ({
  double Function(Pose a, Pose b) distance,

  /// The smallest step that can be a jump, for one that hardly moves.
  double floor,

  /// What it is called when it jumps: "drawn position jumps".
  String jumps,

  /// What it is called when it is off for one frame and back in the next.
  String blinks,
  String unit,
});

const _faded = 0.05;

double _opacity(Shown shown) => shown.drawn['opacity'] ?? 1;

/// A step that no one sees: one end faded out, or both ends out of view, as a looping part wrapping
/// round off screen.
bool _unseen(Shown a, Shown b) =>
    _opacity(a) < _faded ||
    _opacity(b) < _faded ||
    (a.drawn['inView'] == 0 && b.drawn['inView'] == 0);

/// How often something happened, how large it was at most, and when it began.
final class _Tally {
  int count = 0;
  double largest = 0;
  double first = 0;

  void add(double size, double time) {
    if (count == 0) first = time;
    count += 1;
    largest = math.max(largest, size);
  }

  String get times => '$count ${count == 1 ? 'time' : 'times'}';
}

/// The lines a report has on [leap] in [runs], for the node it calls [label]: at most one on its
/// jumps and one on its blinks.
List<String> leapsIn(String label, List<List<Shown>> runs, Leap leap) {
  final jumps = _Tally();
  final blinks = _Tally();
  for (final run in runs) {
    double between(int a, int b) => leap.distance(run[a].drawn, run[b].drawn);

    var span = 0.0;
    for (var i = 1; i < run.length; i += 1) {
      span = math.max(span, between(0, i));
    }
    final allowed = math.max(0.05 * span, leap.floor);
    final steps = [
      for (var i = 1; i < run.length; i += 1)
        JumpStep(size: between(i - 1, i), frameLength: 1, allowed: allowed),
    ];
    for (final i in jumpsIn(steps)) {
      // Left out only here: a step of 0 in `steps` would fake a stop on the frame a moving node
      // fades in.
      if (_unseen(run[i], run[i + 1])) continue;
      jumps.add(steps[i].size, run[i + 1].time);
    }
    // Somewhere else for one frame and back: both steps are large, so neither stands out from its
    // neighbour, and only the round trip shows it.
    for (var i = 1; i < steps.length; i += 1) {
      if (_opacity(run[i]) < _faded) continue;
      final least = math.min(steps[i - 1].size, steps[i].size);
      if (least > allowed && between(i - 1, i + 1) < 0.25 * least) {
        blinks.add(least, run[i].time);
      }
    }
  }
  return [
    if (jumps.count > 0)
      '$label ${leap.jumps} ${jumps.times}, the largest '
          '${formatNumber(jumps.largest)}${leap.unit}, the first at '
          '${formatNumber(jumps.first)} ms',
    if (blinks.count > 0)
      '$label ${leap.blinks} ${blinks.times}, the first at '
          '${formatNumber(blinks.first)} ms',
  ];
}
