import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:gerak/tools.dart' show formatNumber;

import 'capture.dart';
import 'scene_finding.dart';
import 'widget_origin.dart';

/// How many frames in a row count as a fault. Fewer are often the end of a movement, in which the
/// last changes are too small to see.
const _leastFrames = 10;

/// Finds widgets that are built again frame after frame while what they show stays the same.
///
/// It listens to Flutter's own [debugOnRebuildDirtyWidget], and compares the page's pixels where the
/// widget is. Nothing is built or painted for it.
final class SameBuildTracker {
  final _built = <Element>{};
  final _builds = <Element, _Builds>{};
  RebuildDirtyWidgetCallback? _before;

  /// Begins to listen.
  void attach() {
    final before = _before = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      _built.add(element);
      before?.call(element, builtOnce);
    };
  }

  /// Puts back what listened before [attach].
  void detach() {
    debugOnRebuildDirtyWidget = _before;
    _built.clear();
  }

  /// Forgets what was built since the last [sample], after a build that the check itself asked for.
  void forget() => _built.clear();

  /// Looks at what was built for the frame just shown on the page under [root], of which [look] gives
  /// the pixels.
  ///
  /// A frame in which the script touched the page, [touched], ends every run: the app may well build
  /// for that.
  Future<void> sample(
    RenderObject root,
    Size size, {
    required double timeMs,
    required bool touched,
    required Future<Uint8List> Function() look,
  }) async {
    final causes = touched ? const <Element>{} : _outermost(_built);
    _built.clear();
    for (final MapEntry(key: element, value: builds) in _builds.entries) {
      if (!causes.contains(element)) builds.end();
    }

    for (final element in causes) {
      final area = _areaOf(element, root, size);
      if (area == null) {
        _builds[element]?.end();
        continue;
      }
      final page = await look();
      _builds
          .putIfAbsent(element, () => _Builds(WidgetOrigin.of(element)))
          .add(_Shown(page, size.width.ceil(), area), timeMs);
    }
  }

  /// A finding for each widget with a run that was long enough, and showed no change at all.
  List<SameBuildFinding> findings() => [
    for (final builds in _builds.values)
      if ((builds..end()).longest case final run?)
        SameBuildFinding(
          widget: builds.origin.widget,
          place: builds.origin.place,
          frames: run.frames,
          since: run.since,
          message:
              'same build: ${builds.origin} was built again in ${run.frames} frames in a row from '
              '${formatNumber(run.since)} ms, and what it shows stayed the same; use Posed, or listen '
              'to less, so that it is built only for what it shows',
        ),
  ];
}

/// The runs of frames in which one widget was built again.
final class _Builds {
  final WidgetOrigin origin;
  _Run? _now;

  /// The longest run in which nothing changed, of those that are long enough to tell.
  _Run? longest;

  _Builds(this.origin);

  void add(_Shown shown, double timeMs) {
    final run = _now;
    if (run == null) {
      _now = _Run(shown, timeMs);
    } else {
      run.add(shown);
    }
  }

  void end() {
    final run = _now;
    _now = null;
    if (run == null || run.changed || run.frames < _leastFrames) return;
    if (run.frames > (longest?.frames ?? 0)) longest = run;
  }
}

/// Frames in a row in which a widget was built again.
final class _Run {
  final double since;
  final _Shown _first;
  int frames = 1;
  bool changed = false;

  _Run(this._first, this.since);

  void add(_Shown shown) {
    frames += 1;
    changed = changed || !shown.isLike(_first);
  }
}

/// What a widget shows: an [area] of a [page] that is [width] pixels wide.
final class _Shown {
  final Uint8List page;
  final int width;
  final Rect area;

  _Shown(this.page, this.width, this.area);

  bool isLike(_Shown other) =>
      (area.topLeft - other.area.topLeft).distance < .01 &&
      (area.bottomRight - other.area.bottomRight).distance < .01 &&
      differenceBetween(page, other.page, width, within: area) == null;
}

/// Those of [built] that have none of the others above them: what is below is built along with it.
Set<Element> _outermost(Set<Element> built) {
  bool isBelowAnother(Element element) {
    var found = false;
    element.visitAncestorElements((above) => !(found = built.contains(above)));
    return found;
  }

  return {
    for (final element in built)
      if (element.mounted && !isBelowAnother(element)) element,
  };
}

/// Where [element] is on the page under [root], or null where it shows nothing.
Rect? _areaOf(Element element, RenderObject root, Size size) {
  final box = element.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  final area = areaOn(root, box, size);
  return area.isEmpty ? null : area;
}
