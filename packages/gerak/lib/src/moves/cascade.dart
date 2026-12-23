import '../../gerak.dart';
import 'scrub.dart';

/// The rows of a sheet that follows a number from 0 (shut) to 1 (open), such as a bottom sheet's
/// route: each time the sheet opens its rows come in one after another once it is nearly up, and
/// as a finger pulls it down they gather away, the bottom one first, and come back the same way if
/// it springs up again.
///
/// Each row has two nodes, one inside the other, whose opacities multiply so neither fights the
/// other: `<name> i` ([hold]) follows the sheet, and `<name> i in` ([wayIn]) is the row's own way
/// in. Put the row's content in a `Moved` of the inner node, inside a `Moved` of the outer one.
///
/// Build it once, with the number it follows (a plain `engine.value(0)` that the sheet drives,
/// see `routeValue(value:)` in gerak_flutter), then on each opening call [arrive]. When the rows
/// change places, call [follow] with the new order.
///
/// ```dart
/// final share = engine.value(0);
/// final rows = SheetCascade(engine, scene.node, 'queue row')..follow(share, [0, 1, 2]);
/// // The sheet opened, and binds its route to share:
/// final stopWaiting = rows.arrive(share, now: share.current, order: [0, 1, 2]);
/// ```
final class SheetCascade<N> {
  /// How far a row rises as it comes in, and sinks as the sheet is pulled down, in px.
  final double rise;

  /// How long one row takes to come in, in ms.
  final double inMs;

  /// How long each next row waits behind the one above it, in ms.
  final double gapMs;

  /// How far up the sheet is when its rows start coming in.
  final double arriveAt;

  /// How much of the sheet's way down the rows take to gather away as it is pulled.
  final double holdSpan;

  /// Rows only fade, all together, and come in at once, as for reduced motion. Unless given, it
  /// follows the engine's [MotionPolicy], also when that changes later.
  bool get calm => _calm ?? _engine.policy.isReduced;

  /// Gives each outer element a `layout` lane (adding, order 1), for `relayout` to glide rows
  /// that change places.
  final bool layout;

  final bool? _calm;
  final Engine<N> _engine;
  final N Function(String name) _node;
  final String _name;
  final Map<int, GerakElement<N>> _holds = {};
  final Map<int, GerakElement<N>> _ins = {};

  SheetCascade(
    this._engine,
    this._node,
    this._name, {
    this.rise = 40,
    this.inMs = 380,
    this.gapMs = 65,
    this.arriveAt = 0.8,
    this.holdSpan = 0.35,
    this._calm,
    this.layout = false,
  }) {
    if (!(holdSpan > 0 && holdSpan <= 1)) {
      throw ArgumentError.value(holdSpan, 'holdSpan', 'must be in (0, 1]');
    }
    if (!(arriveAt >= 0 && arriveAt <= 1)) {
      throw ArgumentError.value(arriveAt, 'arriveAt', 'must be in [0, 1]');
    }
  }

  /// A row before it comes in: unseen, a little low.
  Pose get out => {'opacity': 0, 'y': rise};

  /// Row [i]'s outer element, which follows the sheet.
  GerakElement<N> hold(int i) => _holds.putIfAbsent(i, () {
    final element = _engine.element(_node('$_name $i'), holdPose(0, 0, 1));
    if (layout) element.lane('layout', mode: LaneMode.add, order: 1);
    return element;
  });

  /// Row [i]'s inner element, its own way in.
  GerakElement<N> wayIn(int i) =>
      _ins.putIfAbsent(i, () => _engine.element(_node('$_name $i in'), out));

  /// Row [place] of [count] (its place down the sheet, from 0) when the sheet is [t] of the way
  /// up: all in at the top; over the first [holdSpan] of the way down each row fades and sinks
  /// over half of that stretch, the bottom one starting at once and the top one last.
  Pose holdPose(double t, int place, int count) {
    final g = ((1 - t) / holdSpan).clamp(0.0, 1.0);
    if (calm) return {'opacity': 1 - g, 'y': 0};
    final from = count <= 1 ? 0.0 : (count - 1 - place) / (count - 1) * 0.5;
    final k = ((g - from) / 0.5).clamp(0.0, 1.0);
    final e = 1 - (1 - k) * (1 - k);
    return {'opacity': 1 - e, 'y': rise * e};
  }

  /// Ties the rows to [share], the sheet's way up, with row `order[i]` the i-th row down the
  /// sheet. Not smoothed: the sheet's own animation, or the finger, leads.
  void follow(Signal share, List<int> order) {
    for (final (place, row) in order.indexed) {
      hold(row).run(
        onValue,
        (double t) => holdPose(t, place, order.length),
        time: share,
      );
    }
  }

  /// The sheet has just opened and is [now] of the way up: the rows wait unseen, then come in one
  /// after another, top first, once [share] reaches [arriveAt]. Only once per call, so a sheet
  /// that springs back up after a drag doesn't play it again. With [calm] they are in at once.
  /// Returns what stops the wait, for a sheet closed before it got there.
  void Function() arrive(
    Signal share, {
    required double now,
    required List<int> order,
  }) {
    if (calm) {
      for (final row in order) {
        wayIn(row)
          ..cut()
          ..run(_jumpTo, const {'opacity': 1.0, 'y': 0.0});
      }
      return () {};
    }
    for (final row in order) {
      wayIn(row)
        ..cut()
        ..run(_jumpTo, out);
    }
    void play() {
      for (final (place, row) in order.indexed) {
        wayIn(row).run(_rowIn, (place: place, cascade: this));
      }
    }

    if (now >= arriveAt) {
      play();
      return () {};
    }
    var done = false;
    late final void Function() off;
    off = _engine.cross(share, arriveAt, (direction) {
      if (done || direction != Direction.forward) return;
      done = true;
      play();
      off();
    });
    return () {
      if (!done) {
        done = true;
        off();
      }
    };
  }
}

/// Puts the pose at once and holds it for a moment: after a `cut`.
final _jumpTo = Move<Pose>(
  (t, _, to, _) => t <= 40 ? to : null,
  name: 'jump to',
);

/// Row `place`'s way in: it waits its turn, then fades in and rises into place.
final _rowIn = Move<({int place, SheetCascade<Object?> cascade})>((t, _, p, _) {
  final c = p.cascade;
  final at = p.place * c.gapMs;
  if (t > at + c.inMs + 40) return null;
  final u = ((t - at) / c.inMs).clamp(0.0, 1.0);
  final e = 1 - (1 - u) * (1 - u) * (1 - u);
  return {'opacity': e, 'y': c.rise * (1 - e)};
}, name: 'row in');
