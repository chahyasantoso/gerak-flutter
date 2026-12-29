import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tracks how many sampled frames a repaint boundary's own recorded pictures change, ignoring
/// nested repaint boundaries inside it.
///
/// Use it in smoothness regression tests to verify that moving a widget, playing an ink ripple,
/// or fading a scrim does not repaint an enclosing sheet, route, or viewport:
///
/// ```dart
/// final route = RepaintTracker.of(tester.renderObject(find.byType(HomePage)));
/// await tester.tap(find.byKey(const ValueKey('open')));
/// for (var i = 0; i < 30; i++) {
///   await tester.pump(const Duration(milliseconds: 16));
///   route.sample();
/// }
/// expect(route.repaints, 0);
/// ```
class RepaintTracker {
  /// The enclosing render object with [RenderObject.isRepaintBoundary] set.
  final RenderObject boundary;

  List<ui.Picture?> _last;
  int _repaints = 0;

  RepaintTracker._(this.boundary) : _last = _directPictures(boundary);

  /// Starts tracking the nearest enclosing repaint boundary at or above [object], snapshotting its
  /// current pictures as the baseline.
  factory RepaintTracker.of(RenderObject object) =>
      RepaintTracker._(repaintBoundaryOf(object));

  /// How many calls to [sample] observed new pictures directly owned by [boundary].
  int get repaints => _repaints;

  /// Compares [boundary]'s current direct pictures against the previous snapshot.
  ///
  /// Increments [repaints] and returns true when [boundary] painted new pictures since the last
  /// baseline.
  bool sample() {
    final current = _directPictures(boundary);
    final changed = _picturesChanged(_last, current);
    _last = current;
    if (changed) _repaints += 1;
    return changed;
  }

  /// Resets [repaints] to zero and records [boundary]'s current pictures as the new baseline.
  void reset() {
    _repaints = 0;
    _last = _directPictures(boundary);
  }
}

/// The nearest render object at or above [object] with [RenderObject.isRepaintBoundary] set.
RenderObject repaintBoundaryOf(RenderObject object) {
  RenderObject? at = object;
  while (at != null) {
    if (at.isRepaintBoundary) return at;
    at = at.parent;
  }
  throw StateError('No repaint boundary above $object');
}

/// Counts [OpacityLayer] nodes whose alpha is strictly between 0 and 255 under [root] (or across
/// all [RenderView]s of [tester] when [root] is omitted).
///
/// Each fractional [OpacityLayer] triggers an offscreen `saveLayer` pass on the GPU, so smoothness
/// tests can assert this stays `0` across a transition.
int fractionalOpacityLayerCount(WidgetTester tester, {Layer? root}) {
  if (root != null) return _countFractionalOpacityLayers(root);
  var total = 0;
  for (final view in tester.binding.renderViews) {
    total += _countFractionalOpacityLayers(view.debugLayer);
  }
  return total;
}

List<ui.Picture?> _directPictures(RenderObject boundary) {
  final out = <ui.Picture?>[];
  final nested = <Layer>{};
  void findNested(RenderObject ro) {
    ro.visitChildren((child) {
      if (child.isRepaintBoundary) {
        if (child.debugLayer case final layer?) nested.add(layer);
      } else {
        findNested(child);
      }
    });
  }

  findNested(boundary);
  void walk(Layer? layer) {
    if (layer == null || nested.contains(layer)) return;
    if (layer is PictureLayer) out.add(layer.picture);
    if (layer is ContainerLayer) {
      var child = layer.firstChild;
      while (child != null) {
        walk(child);
        child = child.nextSibling;
      }
    }
  }

  walk(boundary.debugLayer);
  return out;
}

bool _picturesChanged(List<ui.Picture?> a, List<ui.Picture?> b) {
  if (a.length != b.length) return true;
  for (var i = 0; i < a.length; i += 1) {
    if (!identical(a[i], b[i])) return true;
  }
  return false;
}

int _countFractionalOpacityLayers(Layer? root) {
  var count = 0;
  void walk(Layer? layer) {
    if (layer == null) return;
    if (layer is OpacityLayer) {
      final a = layer.alpha;
      if (a != null && a > 0 && a < 255) count += 1;
    }
    if (layer is ContainerLayer) {
      var child = layer.firstChild;
      while (child != null) {
        walk(child);
        child = child.nextSibling;
      }
    }
  }

  walk(root);
  return count;
}
