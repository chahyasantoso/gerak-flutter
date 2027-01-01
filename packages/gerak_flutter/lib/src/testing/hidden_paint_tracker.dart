import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/tools.dart' show formatNumber;

import '../widget.dart';
import 'capture.dart';
import 'paint_probe.dart';
import 'scene_finding.dart';
import 'widget_origin.dart';

/// The smallest part of the page that is looked at: smaller things cost little.
const _leastShare = .25;

/// How many frames in a row count as a fault. Fewer may be something that is kept ready for a moment.
const _leastFrames = 20;

/// How long something that was seen is left alone. Looking means drawing the page once more.
const _restFrames = 10;

/// Finds large [RepaintBoundary]s that are painted frame after frame while nothing of them is seen.
///
/// The page is drawn once more with the boundary's layer moved far away. Where that looks the same,
/// something lies over it, or there is nothing on it.
final class HiddenPaintTracker {
  final _painted = <RenderBox, _Painted>{};

  /// Looks at the frame just shown on the page under [root], of which [look] gives the pixels.
  Future<void> sample(
    WidgetTester tester,
    Element root,
    Size size, {
    required Future<Uint8List> Function() look,
  }) async {
    final pageBox = root.findRenderObject()!;
    final pageLayer = pageBox.debugLayer! as OffsetLayer;
    final found = _boundariesOf(root);
    for (final MapEntry(key: box, value: painted) in _painted.entries) {
      if (!found.containsKey(box)) painted.seen();
    }

    final hidden = <RenderObject>{};
    for (final MapEntry(key: box, value: origin) in found.entries) {
      if (_isBelow(box, hidden)) {
        _painted[box]?.seen();
        continue;
      }
      final area = areaOn(pageBox, box, size);
      final share = area.isEmpty
          ? 0.0
          : area.width * area.height / (size.width * size.height);
      final painted = _painted[box] ??= _Painted(box, origin);
      if (!painted.isPaintedAgain() || share <= _leastShare) {
        painted.seen();
        continue;
      }
      if (painted.isResting()) continue;
      final without = await _pageWithout(
        tester,
        pageLayer,
        box.debugLayer! as OffsetLayer,
        size,
      );
      final isHidden =
          differenceBetween(await look(), without, size.width.ceil()) == null;
      if (isHidden) {
        painted.unseen(share);
        hidden.add(box);
      } else {
        painted
          ..seen()
          ..rest();
      }
    }
  }

  /// A finding for each boundary that was painted unseen for long enough. What is inside it isn't
  /// told once more.
  List<HiddenPaintFinding> findings() {
    final faults = Map.of(_painted)
      ..removeWhere((_, painted) => painted.most < _leastFrames);
    return [
      for (final MapEntry(key: box, value: painted) in faults.entries)
        if (!_isBelow(box, faults.keys.toSet()))
          HiddenPaintFinding(
            label: painted.label,
            frames: painted.most,
            screenShare: painted.share,
            message:
                'hidden paint: ${painted.label} (${formatNumber(painted.share * 100)}% of the screen) '
                'was painted again in ${painted.most} frames in a row, and nothing of it can be seen: '
                'something lies over it, or there is nothing on it',
          ),
    ];
  }
}

/// What is known of one boundary.
final class _Painted {
  final _Origin _origin;
  final RepaintTracker _tracker;
  int _unseen = 0;
  int _resting = 0;

  /// The most frames in a row in which it was painted unseen.
  int most = 0;

  /// The largest share of the page it had meanwhile.
  double share = 0;

  /// What to call it: known once it was painted unseen.
  String label = '';

  _Painted(RenderBox box, this._origin) : _tracker = RepaintTracker.of(box);

  bool isPaintedAgain() => _tracker.sample();

  bool isResting() => _resting > 0 && _resting-- > 0;

  void rest() => _resting = _restFrames;

  void seen() => _unseen = 0;

  void unseen(double share) {
    if (most == 0) {
      label = _origin.moved ?? '${WidgetOrigin.of(_origin.element)}';
    }
    _unseen += 1;
    if (_unseen > most) most = _unseen;
    if (share > this.share) this.share = share;
  }
}

/// The [element] that made a boundary, and the name of the [moved] node it is in.
typedef _Origin = ({Element element, String? moved});

/// The boundaries on the page under [root], the outer ones first, without those of a covered route.
Map<RenderBox, _Origin> _boundariesOf(Element root) {
  final found = <RenderBox, _Origin>{};
  void visit(Element element, String? moved) {
    if (element.widget case Moved(:final node) when node.name.isNotEmpty) {
      moved = node.name;
    }
    if (element case RenderObjectElement(renderObject: final RenderBox box)
        when box.isRepaintBoundary && box.hasSize && element != root) {
      found[box] = (element: element, moved: moved);
    }
    element.debugVisitOnstageChildren((child) => visit(child, moved));
  }

  visit(root, null);
  return found;
}

bool _isBelow(RenderObject box, Set<RenderObject> others) {
  for (var above = box.parent; above != null; above = above.parent) {
    if (others.contains(above)) return true;
  }
  return false;
}

/// The pixels of the page without what is on [layer].
Future<Uint8List> _pageWithout(
  WidgetTester tester,
  OffsetLayer page,
  OffsetLayer layer,
  Size size,
) async {
  final offset = layer.offset;
  layer.offset = const Offset(1e7, 1e7);
  try {
    final image = (await tester.runAsync(
      () => page.toImage(Offset.zero & size),
    ))!;
    final pixels = await pixelBytes(tester, image);
    image.dispose();
    return pixels;
  } finally {
    layer.offset = offset;
  }
}
