import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Direction, Engine, Signal, Value;
import 'package:gerak/moves.dart' show GerakMotion, SpringOptions, rubberBand;

/// How a section's travel through the view maps to 0 to 1.
enum ScrollSpan {
  /// 0 as the section's start enters the view's end, 1 as its end leaves the view's start.
  pass,

  /// 0 when the section's start meets the view's start, 1 when its end meets the view's end. A
  /// section shorter than the view steps from 0 to 1 as its start passes the view's start.
  pin,
}

/// The share in [0, 1] for a scroll position, in the scroll axis's own units.
///
/// Without [sectionStart] it is how far [pixels] is through the scroll range from [minExtent] to
/// [maxExtent], and 0 when there is no range. With it, [sectionStart] is where the section starts
/// relative to the view's start and [sectionSize] its length, and [span] says how its travel
/// through a view of [viewSize] maps to 0 to 1. Pure, so it can be checked on numbers alone.
double scrollShare({
  required double pixels,
  required double minExtent,
  required double maxExtent,
  required double viewSize,
  double? sectionStart,
  double sectionSize = 0,
  ScrollSpan span = ScrollSpan.pass,
}) {
  double clamp01(double v) => v.isNaN ? 0 : v.clamp(0.0, 1.0);
  if (sectionStart == null) {
    final range = maxExtent - minExtent;
    return range <= 0 ? 0 : clamp01((pixels - minExtent) / range);
  }
  switch (span) {
    case ScrollSpan.pass:
      final denom = sectionSize + viewSize;
      return denom <= 0 ? 0 : clamp01((viewSize - sectionStart) / denom);
    case ScrollSpan.pin:
      final denom = sectionSize - viewSize;
      if (denom <= 0) return sectionStart <= 0 ? 1 : 0;
      return clamp01(-sectionStart / denom);
  }
}

sealed class _ScrollSource {
  const _ScrollSource();
}

final class _SingleSource extends _ScrollSource {
  final ScrollController controller;
  final GlobalKey? section;
  final ScrollSpan span;
  const _SingleSource(this.controller, this.section, this.span);
}

final class _NestedSource extends _ScrollSource {
  final ScrollController outer;
  final ScrollController? inner;
  final double? headerExtent;
  const _NestedSource(this.outer, this.inner, this.headerExtent);
}

final class _MetricsSnapshot {
  final double pixels;
  final double minExtent;
  final double maxExtent;
  final double viewSize;

  const _MetricsSnapshot({
    required this.pixels,
    required this.minExtent,
    required this.maxExtent,
    required this.viewSize,
  });

  static _MetricsSnapshot? fromMetrics(ScrollMetrics metrics) {
    if (!metrics.hasContentDimensions || !metrics.hasViewportDimension) {
      return null;
    }
    return _MetricsSnapshot(
      pixels: metrics.pixels,
      minExtent: metrics.minScrollExtent,
      maxExtent: metrics.maxScrollExtent,
      viewSize: metrics.viewportDimension,
    );
  }
}

typedef _ScrollSample = ({double share, double pixels, double overscroll});

double _positionOverscroll(double pixels, double minExtent, double maxExtent) {
  if (pixels < minExtent) return pixels - minExtent;
  if (pixels > maxExtent) return pixels - maxExtent;
  return 0;
}

double _overscrollGive(double viewportDimension) {
  if (viewportDimension.isFinite && viewportDimension > 0) {
    return math.max(1.0, viewportDimension * 0.55);
  }
  return 120.0;
}

/// A scroll-driven [Value] in [0, 1] from one or more [ScrollController]s, with [overscroll] in
/// logical pixels, crossing listeners, and a [stop]. Made by [scrollValue] or [nestedScrollValue].
final class ScrollValue {
  /// The normalized scroll share in [0, 1], set only when it changes. A move on it spans the
  /// travel with `ms: 1`.
  ///
  /// Note that `value.speed` is normalized to `[0, 1]` (**shares/sec**), so its magnitude varies
  /// with the list's scroll extent. For a smoothed scroll velocity in logical **px/sec**, use
  /// [scrollSpeed].
  final Value value;

  /// Overscroll distance in logical pixels (`< 0` past the leading edge, `> 0` past the trailing
  /// edge, `0` inside scroll bounds).
  ///
  /// Updated automatically from `ScrollPosition.pixels` on bouncing physics (such as iOS
  /// [BouncingScrollPhysics]), and from [OverscrollNotification] via [ScrollValueRefresh] on
  /// clamping physics (such as Android [ClampingScrollPhysics]), springing back to `0` on
  /// [ScrollEndNotification].
  final Value overscroll;

  final Engine<Object?> _engine;
  final _ScrollSource _source;
  final Value _pixels;
  final Value _pixelSpeed;
  final Set<void Function()> _stops = {};

  double _current;
  double _currentPixels;
  double _currentPixelSpeed = 0;
  double _currentOverscroll;
  bool _clampingOverscroll = false;
  double _clampingOverscrollRaw = 0;
  _MetricsSnapshot? _outerMetrics;
  _MetricsSnapshot? _innerMetrics;
  bool _stopped = false;

  ScrollValue._(this._engine, this._source, _ScrollSample? initial)
    : _current = initial?.share ?? 0,
      _currentPixels = initial?.pixels ?? 0,
      _currentOverscroll = initial?.overscroll ?? 0,
      value = _engine.value(initial?.share ?? 0),
      overscroll = _engine.value(initial?.overscroll ?? 0),
      _pixels = _engine.value(initial?.pixels ?? 0),
      _pixelSpeed = _engine.value(0) {
    switch (_source) {
      case _SingleSource(:final controller):
        controller.addListener(refresh);
      case _NestedSource(:final outer, :final inner):
        outer.addListener(refresh);
        inner?.addListener(refresh);
    }
  }

  /// Reads the scroll position again and updates [value], [overscroll], and internal pixel speed
  /// when changed. Scrolling calls it already; [ScrollValueRefresh] calls it when the scroll
  /// view's size, content, or nested scroll positions change. Call it yourself after a layout
  /// change that moves or resizes a tracked section without triggering a scroll metric change.
  void refresh() {
    if (_stopped) return;
    final sample = _readSample();
    if (sample == null) return;
    if (sample.share != _current) {
      _current = sample.share;
      value.set(sample.share);
    }
    if (sample.pixels != _currentPixels) {
      _currentPixels = sample.pixels;
      _pixels.set(sample.pixels);
      final speed = _pixels.speed;
      if (speed != _currentPixelSpeed) {
        _currentPixelSpeed = speed;
        _pixelSpeed.set(speed);
      }
    }
    if (!_clampingOverscroll && sample.overscroll != _currentOverscroll) {
      _currentOverscroll = sample.overscroll;
      overscroll.set(sample.overscroll);
    }
  }

  /// Resets [value] to [to], [overscroll] to `0`, and internal pixel velocity to `0` immediately
  /// (jumping any smoothing), for when the scroll view detaches and will reattach at another
  /// position next time.
  void reset([double to = 0]) {
    if (_stopped) return;
    _current = to;
    value.set(to, jump: true);
    _currentPixels = 0;
    _pixels.set(0, jump: true);
    _currentPixelSpeed = 0;
    _pixelSpeed.set(0, jump: true);
    _clampingOverscroll = false;
    _clampingOverscrollRaw = 0;
    _currentOverscroll = 0;
    overscroll.set(0, jump: true);
  }

  /// Calls [listener] with [Direction.forward] when [value] goes from below [at] to [at] or above,
  /// and [Direction.back] the other way; never at creation. Returns its unsubscribe.
  void Function() cross(
    double at,
    void Function(Direction direction) listener,
  ) {
    if (_stopped) return () {};
    final off = _engine.cross(value, at, listener);
    late final void Function() stop;
    stop = () {
      _stops.remove(stop);
      off();
    };
    _stops.add(stop);
    return stop;
  }

  /// Stops listening to the controller(s) and removes every crossing listener; [value] and
  /// [overscroll] keep their last numbers. Call it before disposing the controller(s).
  void stop() {
    if (_stopped) return;
    _stopped = true;
    switch (_source) {
      case _SingleSource(:final controller):
        controller.removeListener(refresh);
      case _NestedSource(:final outer, :final inner):
        outer.removeListener(refresh);
        inner?.removeListener(refresh);
    }
    for (final off in [..._stops]) {
      off();
    }
    _stops.clear();
  }

  bool _acceptsDepth(int depth) => switch (_source) {
    _SingleSource() => depth == 0,
    _NestedSource() => true,
  };

  void _recordNestedMetrics(int depth, ScrollMetrics metrics) {
    switch (_source) {
      case _SingleSource():
        return;
      case _NestedSource(:final inner):
        final snapshot = _MetricsSnapshot.fromMetrics(metrics);
        if (snapshot == null) return;
        if (depth == 0) {
          _outerMetrics = snapshot;
        } else if (inner == null) {
          _innerMetrics = snapshot;
        }
    }
  }

  void _onMetrics(ScrollMetricsNotification notification) {
    if (_stopped) return;
    _recordNestedMetrics(notification.depth, notification.metrics);
    refresh();
  }

  void _onScrollUpdate(ScrollUpdateNotification notification) {
    if (_stopped) return;
    _recordNestedMetrics(notification.depth, notification.metrics);
    if (_acceptsDepth(notification.depth) &&
        _clampingOverscroll &&
        (notification.scrollDelta ?? 0) != 0) {
      _clampingOverscroll = false;
      _clampingOverscrollRaw = 0;
      if (_currentOverscroll != 0) {
        _currentOverscroll = 0;
        overscroll.set(0);
      }
    }
    refresh();
  }

  void _onOverscroll(OverscrollNotification notification) {
    if (_stopped || !_acceptsDepth(notification.depth)) return;
    _recordNestedMetrics(notification.depth, notification.metrics);
    _clampingOverscroll = true;
    _clampingOverscrollRaw += notification.overscroll;
    final banded = rubberBand(
      _clampingOverscrollRaw,
      min: 0,
      max: 0,
      give: _overscrollGive(notification.metrics.viewportDimension),
    );
    if (banded != _currentOverscroll) {
      _currentOverscroll = banded;
      overscroll.set(banded);
    }
  }

  void _onScrollEnd(ScrollEndNotification notification) {
    if (_stopped || !_acceptsDepth(notification.depth)) return;
    _recordNestedMetrics(notification.depth, notification.metrics);
    if (_currentPixelSpeed != 0) {
      _currentPixelSpeed = 0;
      _pixelSpeed.set(0);
    }
    if (_clampingOverscroll) {
      _clampingOverscroll = false;
      _clampingOverscrollRaw = 0;
      _currentOverscroll = 0;
      overscroll.flingTo(
        points: const [0],
        spring: GerakMotion.standardDefaults.spatial.fast,
      );
    }
    refresh();
  }

  _ScrollSample? _readSample() => switch (_source) {
    _SingleSource(:final controller, :final section, :final span) =>
      _readSingle(controller, section, span),
    _NestedSource(:final outer, :final inner, :final headerExtent) =>
      _readNested(outer, inner, headerExtent, _outerMetrics, _innerMetrics),
  };
}

/// Drives an engine [Value] in [0, 1] from [controller]'s scroll, on the scroll view's own axis.
///
/// Without [section] it is the whole scroll range. With [section], a key on a widget inside the
/// scroll view, it is that widget's travel through the view as [span] says. Supports all four
/// axis directions (`down`, `up`, `right`, `left`, including `reverse: true`).
///
/// The number is read now (`0` while the controller has no scroll view or the section is not laid
/// out), on every scroll, and on [ScrollValue.refresh]. Wrap the scroll view in
/// [ScrollValueRefresh] so layout changes, clamping overscroll notifications, and scroll-end
/// velocity resets are reported automatically.
ScrollValue scrollValue(
  Engine<Object?> engine,
  ScrollController controller, {
  GlobalKey? section,
  ScrollSpan span = ScrollSpan.pass,
}) {
  final source = _SingleSource(controller, section, span);
  return ScrollValue._(engine, source, _readSingle(controller, section, span));
}

/// Drives a continuous [ScrollValue] in [0, 1] across a [NestedScrollView]'s [outer] header and
/// [inner] scrollable body.
///
/// Combines the outer and inner scroll extents (`totalPixels = outer.pixels + inner.pixels`,
/// `totalMin = outer.minScrollExtent + inner.minScrollExtent`,
/// `totalMax = outer.maxScrollExtent + inner.maxScrollExtent`) so [ScrollValue.value] progresses
/// smoothly from `0` to `1` across both outer header collapse and inner body scroll, while
/// [ScrollValue.overscroll] and [scrollSpeed] track both positions.
///
/// When [inner] is omitted (the typical `NestedScrollView` setup where the inner body uses
/// `PrimaryScrollController`), wrap the `NestedScrollView` in [ScrollValueRefresh] so inner scroll
/// notifications (`depth >= 1`) are forwarded automatically. When [headerExtent] is provided, it
/// overrides the outer position's `maxScrollExtent` when computing the combined scroll range.
ScrollValue nestedScrollValue(
  Engine<Object?> engine, {
  required ScrollController outer,
  ScrollController? inner,
  double? headerExtent,
}) {
  final source = _NestedSource(outer, inner, headerExtent);
  return ScrollValue._(
    engine,
    source,
    _readNested(outer, inner, headerExtent, null, null),
  );
}

/// Returns a spring-smoothed [Signal] of [scroll]'s velocity in logical **pixels per second**.
///
/// Positive values indicate forward scrolling (increasing scroll offset), negative values indicate
/// backward scrolling, and the signal springs back to `0` and sleeps cleanly after
/// [ScrollEndNotification]. Works directly with `engine.watch`, `engine.cross`, and `scrub`.
///
/// Defaults to [GerakMotion.standardDefaults]'s `effects.fast` critically damped spring; override
/// with [spring] or explicit [stiffness] and [damping].
Signal scrollSpeed(
  ScrollValue scroll, {
  SpringOptions? spring,
  double? stiffness,
  double? damping,
}) => scroll._engine.smooth(
  scroll._pixelSpeed,
  spring: spring ?? GerakMotion.standardDefaults.effects.fast,
  stiffness: stiffness,
  damping: damping,
);

/// Reads a single-controller scroll sample, or `null` when dimensions are not ready.
_ScrollSample? _readSingle(
  ScrollController controller,
  GlobalKey? section,
  ScrollSpan span,
) {
  if (controller.positions.length != 1) return null;
  final position = controller.position;
  if (!position.hasContentDimensions || !position.hasViewportDimension) {
    return null;
  }
  final rawOverscroll = _positionOverscroll(
    position.pixels,
    position.minScrollExtent,
    position.maxScrollExtent,
  );
  if (section == null) {
    return (
      share: scrollShare(
        pixels: position.pixels,
        minExtent: position.minScrollExtent,
        maxExtent: position.maxScrollExtent,
        viewSize: position.viewportDimension,
      ),
      pixels: position.pixels,
      overscroll: rawOverscroll,
    );
  }
  final box = section.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  final viewport = RenderAbstractViewport.maybeOf(box);
  if (viewport == null) return null;
  // getOffsetToReveal(box, 0) returns the scroll offset where the box's leading edge in the
  // viewport's axisDirection meets the viewport's leading edge, handling both normal
  // (down/right) and reversed (up/left) axes.
  final reveal = viewport.getOffsetToReveal(box, 0).offset;
  return (
    share: scrollShare(
      pixels: position.pixels,
      minExtent: position.minScrollExtent,
      maxExtent: position.maxScrollExtent,
      viewSize: position.viewportDimension,
      sectionStart: reveal - position.pixels,
      sectionSize: position.axis == Axis.vertical
          ? box.size.height
          : box.size.width,
      span: span,
    ),
    pixels: position.pixels,
    overscroll: rawOverscroll,
  );
}

_ScrollSample? _readNested(
  ScrollController outer,
  ScrollController? inner,
  double? headerExtent,
  _MetricsSnapshot? cachedOuter,
  _MetricsSnapshot? cachedInner,
) {
  final outerMetrics = outer.positions.length == 1
      ? (_MetricsSnapshot.fromMetrics(outer.position) ?? cachedOuter)
      : cachedOuter;
  final innerMetrics = inner != null && inner.positions.length == 1
      ? (_MetricsSnapshot.fromMetrics(inner.position) ?? cachedInner)
      : cachedInner;
  if (outerMetrics == null && innerMetrics == null) return null;

  final outerPixels = outerMetrics?.pixels ?? 0;
  final outerMin = outerMetrics?.minExtent ?? 0;
  final outerActualMax = outerMetrics?.maxExtent ?? 0;
  final outerMax = headerExtent ?? outerActualMax;

  final innerPixels = innerMetrics?.pixels ?? 0;
  final innerMin = innerMetrics?.minExtent ?? 0;
  final innerMax = innerMetrics?.maxExtent ?? 0;

  final totalPixels = outerPixels + innerPixels;
  final totalMin = outerMin + innerMin;
  final totalMax = outerMax + innerMax;
  final viewSize = innerMetrics?.viewSize ?? outerMetrics?.viewSize ?? 0;

  final outerOverscroll = outerMetrics == null
      ? 0.0
      : _positionOverscroll(outerPixels, outerMin, outerActualMax);
  final innerOverscroll = innerMetrics == null
      ? 0.0
      : _positionOverscroll(innerPixels, innerMin, innerMax);

  return (
    share: scrollShare(
      pixels: totalPixels,
      minExtent: totalMin,
      maxExtent: totalMax,
      viewSize: viewSize,
    ),
    pixels: totalPixels,
    overscroll: outerOverscroll + innerOverscroll,
  );
}

/// Forwards scroll lifecycle and layout notifications inside [child] to each [ScrollValue] in
/// [scroll].
///
/// Handles [ScrollMetricsNotification] (initial layout and size/content changes),
/// [ScrollUpdateNotification] (scroll updates and nested inner scroll metrics),
/// [OverscrollNotification] (clamping physics overscroll), and [ScrollEndNotification] (zeroing
/// pixel speed and springing clamping overscroll back to `0`), always returning `false` so
/// notifications continue bubbling.
class ScrollValueRefresh extends StatelessWidget {
  /// The scroll values to refresh and update from scroll notifications inside [child].
  final List<ScrollValue> scroll;

  /// The scrollable part of the app.
  final Widget child;

  /// Creates a [ScrollValueRefresh] listening to scroll notifications below [child].
  const ScrollValueRefresh({
    super.key,
    required this.scroll,
    required this.child,
  });

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          for (final s in scroll) {
            s._onMetrics(notification);
          }
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollUpdateNotification) {
              for (final s in scroll) {
                s._onScrollUpdate(notification);
              }
            } else if (notification is OverscrollNotification) {
              for (final s in scroll) {
                s._onOverscroll(notification);
              }
            } else if (notification is ScrollEndNotification) {
              for (final s in scroll) {
                s._onScrollEnd(notification);
              }
            }
            return false;
          },
          child: child,
        ),
      );
}

/// Whether the platform asks for less motion (the accessibility setting that turns animations off).
/// Read it in build, never inside a move, and pass the answer to the code that starts runs.
bool reducedMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;
