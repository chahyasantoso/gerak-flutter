import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Direction, Engine, Value;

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

/// A scroll-driven [Value] in [0, 1] from a [ScrollController], with crossing listeners and a
/// [stop]. Made by [scrollValue].
final class ScrollValue {
  /// The number in [0, 1], set only when it changes. A move on it spans the travel with `ms: 1`.
  final Value value;

  final Engine<Object?> _engine;
  final ScrollController _controller;
  final GlobalKey? _section;
  final ScrollSpan _span;
  final Set<void Function()> _stops = {};
  double _current;
  bool _stopped = false;

  ScrollValue._(
    this._engine,
    this._controller,
    this._section,
    this._span,
    this._current,
  ) : value = _engine.value(_current) {
    _controller.addListener(refresh);
  }

  /// Reads the scroll position again and sets [value] if the number changed. Scrolling calls it
  /// already; [ScrollValueRefresh] calls it when the scroll view's size or content changes. Call
  /// it yourself after a layout change that moves or resizes the section without either.
  void refresh() {
    if (_stopped) return;
    final next = _read(_controller, _section, _span);
    if (next == null || next == _current) return;
    _current = next;
    value.set(next);
  }

  /// Resets [value] to [to] immediately (jumping any smoothing), for when the scroll view
  /// detaches and will reattach at another position next time.
  void reset([double to = 0]) {
    if (_stopped) return;
    _current = to;
    value.set(to, jump: true);
  }

  /// Calls [listener] with [Direction.forward] when the number goes from below [at] to [at] or
  /// above, and [Direction.back] the other way; never at creation. Returns its unsubscribe.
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

  /// Stops listening to the controller and removes every crossing listener; [value] keeps its last
  /// number. Call it before disposing the controller.
  void stop() {
    if (_stopped) return;
    _stopped = true;
    _controller.removeListener(refresh);
    for (final off in [..._stops]) {
      off();
    }
    _stops.clear();
  }
}

/// Drives an engine [Value] in [0, 1] from [controller]'s scroll, on the scroll view's own axis.
///
/// Without [section] it is the whole scroll range. With [section], a key on a widget inside the
/// scroll view, it is that widget's travel through the view as [span] says. The number is read now
/// (0 while the controller has no scroll view or the section is not laid out), on every scroll, and
/// on [ScrollValue.refresh]; wrap the scroll view in [ScrollValueRefresh] so it is also read when
/// the view first lays out and when its size or content changes. The view's axis direction must be
/// down or right, as in a scroll view that is not reversed.
ScrollValue scrollValue(
  Engine<Object?> engine,
  ScrollController controller, {
  GlobalKey? section,
  ScrollSpan span = ScrollSpan.pass,
}) => ScrollValue._(
  engine,
  controller,
  section,
  span,
  _read(controller, section, span) ?? 0,
);

/// Null when there is nothing to read yet.
double? _read(
  ScrollController controller,
  GlobalKey? section,
  ScrollSpan span,
) {
  if (controller.positions.length != 1) return null;
  final position = controller.position;
  if (!position.hasContentDimensions || !position.hasViewportDimension) {
    return null;
  }
  if (section == null) {
    return scrollShare(
      pixels: position.pixels,
      minExtent: position.minScrollExtent,
      maxExtent: position.maxScrollExtent,
      viewSize: position.viewportDimension,
    );
  }
  final box = section.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  final viewport = RenderAbstractViewport.maybeOf(box);
  if (viewport == null) return null;
  // The scroll offset at which the section's start meets the view's start.
  final reveal = viewport.getOffsetToReveal(box, 0).offset;
  return scrollShare(
    pixels: position.pixels,
    minExtent: position.minScrollExtent,
    maxExtent: position.maxScrollExtent,
    viewSize: position.viewportDimension,
    sectionStart: reveal - position.pixels,
    sectionSize: position.axis == Axis.vertical
        ? box.size.height
        : box.size.width,
    span: span,
  );
}

/// Calls [ScrollValue.refresh] on each of [scroll] when the scroll view below first lays out and
/// whenever its size or content changes, which scrolling alone does not report.
class ScrollValueRefresh extends StatelessWidget {
  /// The scroll values to refresh when a scroll inside [child] ends or its layout changes.
  final List<ScrollValue> scroll;

  /// The scrollable part of the app.
  final Widget child;

  const ScrollValueRefresh({
    super.key,
    required this.scroll,
    required this.child,
  });

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          for (final s in scroll) {
            s.refresh();
          }
          return false;
        },
        child: child,
      );
}

/// Whether the platform asks for less motion (the accessibility setting that turns animations off).
/// Read it in build, never inside a move, and pass the answer to the code that starts runs.
bool reducedMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;
