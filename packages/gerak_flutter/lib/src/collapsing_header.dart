import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Engine, Signal;
import 'package:gerak/moves.dart'
    show decayRateFast, nearestPoint, projectedEnd;

import 'scroll.dart';
import 'stage.dart';

/// A widgets-only collapsing header driven by [ScrollValue] that transitions from
/// [expandedHeight] to [collapsedHeight] as [controller] scrolls, propagating overscroll for
/// stretch effects and optionally snapping open or shut on scroll release.
///
/// It makes the scroll view for [slivers] itself, under the header and with room for the header's
/// collapse before the first sliver, so the content moves exactly as far as the finger while the
/// header shrinks.
///
/// Uses [GerakStageScope.of] when [engine] is omitted. When [snap] is enabled and a scroll ends
/// while the header is partially collapsed (`0 < pixels < expandedHeight - collapsedHeight`), it
/// projects the landing offset with [projectedEnd] and snaps to the nearest endpoint via
/// [nearestPoint], jumping immediately when `engine.policy` is reduced or platform reduced motion
/// is active.
class CollapsingHeader extends StatefulWidget {
  /// Engine driving the internal [ScrollValue], smoothed speed, and overscroll spring.
  ///
  /// When omitted, resolved from [GerakStageScope.of] in `didChangeDependencies`.
  final Engine<Object?>? engine;

  /// Scroll controller of the scroll view that holds [slivers].
  final ScrollController controller;

  /// Header height in logical pixels when fully expanded (`progress == 0`).
  final double expandedHeight;

  /// Header height in logical pixels when fully collapsed (`progress == 1`).
  final double collapsedHeight;

  /// Whether to snap the header fully open (`0`) or fully shut
  /// (`expandedHeight - collapsedHeight`) when a scroll ends mid-collapse.
  final bool snap;

  /// Duration of the snap animation when [snap] is enabled and motion is not reduced.
  final Duration snapDuration;

  /// Builds the header for the current collapse [progress] in `[0, 1]` (`0` is expanded, `1` is
  /// collapsed) and [overscroll] in logical pixels (`< 0` when pulling past the leading edge).
  final Widget Function(
    BuildContext context,
    double progress,
    double overscroll,
  )
  builder;

  /// The scrolling content below the header.
  final List<Widget> slivers;

  /// Physics of the scroll view that holds [slivers].
  final ScrollPhysics? physics;

  /// Creates a [CollapsingHeader].
  ///
  /// Requires [collapsedHeight] `>= 0` and [expandedHeight] `> collapsedHeight`.
  const CollapsingHeader({
    super.key,
    this.engine,
    required this.controller,
    required this.expandedHeight,
    required this.collapsedHeight,
    this.snap = true,
    this.snapDuration = const Duration(milliseconds: 240),
    required this.builder,
    this.physics,
    required this.slivers,
  }) : assert(collapsedHeight >= 0, 'collapsedHeight must be >= 0'),
       assert(
         expandedHeight > collapsedHeight,
         'expandedHeight must be > collapsedHeight',
       );

  @override
  State<CollapsingHeader> createState() => _CollapsingHeaderState();
}

class _CollapsingHeaderState extends State<CollapsingHeader> {
  Engine<Object?>? _engine;
  ScrollValue? _scroll;
  Signal? _speedSignal;
  void Function()? _stopOverscrollWatch;

  double _progress = 0;
  double _overscroll = 0;
  bool _snapping = false;

  double get _collapseRange => widget.expandedHeight - widget.collapsedHeight;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerScroll);
    _progress = _readProgress();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final resolved = widget.engine ?? GerakStageScope.of(context).engine;
    if (!identical(_engine, resolved)) {
      _teardownScroll();
      _bindScroll(resolved, widget.controller);
    }
  }

  @override
  void didUpdateWidget(CollapsingHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controllerChanged = oldWidget.controller != widget.controller;
    final engineChanged = oldWidget.engine != widget.engine;
    if (controllerChanged) {
      oldWidget.controller.removeListener(_onControllerScroll);
      widget.controller.addListener(_onControllerScroll);
    }
    if (controllerChanged || engineChanged) {
      final resolved = widget.engine ?? GerakStageScope.of(context).engine;
      if (controllerChanged || !identical(_engine, resolved)) {
        _teardownScroll();
        _bindScroll(resolved, widget.controller);
      }
      if (controllerChanged) {
        _progress = _readProgress();
      }
    }
    if (oldWidget.expandedHeight != widget.expandedHeight ||
        oldWidget.collapsedHeight != widget.collapsedHeight) {
      _progress = _readProgress();
    }
  }

  void _bindScroll(Engine<Object?> engine, ScrollController controller) {
    _engine = engine;
    final scroll = scrollValue(engine, controller);
    _scroll = scroll;
    _speedSignal = scrollSpeed(scroll);
    _overscroll = scroll.overscroll.current;
    _stopOverscrollWatch = engine.watch(scroll.overscroll, _onOverscrollChange);
  }

  void _teardownScroll() {
    _stopOverscrollWatch?.call();
    _stopOverscrollWatch = null;
    _scroll?.stop();
    _scroll = null;
    _speedSignal = null;
    _engine = null;
  }

  double _readProgress() {
    final controller = widget.controller;
    if (controller.positions.length != 1) return 0;
    final pos = controller.position;
    if (!pos.hasContentDimensions || !pos.hasViewportDimension) return 0;
    final range = _collapseRange;
    if (range <= 0) return 0;
    return ((pos.pixels - pos.minScrollExtent) / range).clamp(0.0, 1.0);
  }

  void _onControllerScroll() {
    if (!mounted) return;
    _scroll?.refresh();
    final next = _readProgress();
    final nextOverscroll = _scroll?.overscroll.current ?? _overscroll;
    if (next != _progress || nextOverscroll != _overscroll) {
      setState(() {
        _progress = next;
        _overscroll = nextOverscroll;
      });
    }
  }

  void _onOverscrollChange(double value) {
    if (!mounted) return;
    if ((value - _overscroll).abs() > 1e-6) {
      setState(() {
        _overscroll = value;
      });
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) {
        _snapping = false;
      }
      return false;
    }
    if (notification is ScrollEndNotification) {
      if (_snapping) {
        _snapping = false;
        return false;
      }
      _maybeSnap();
    }
    return false;
  }

  void _maybeSnap() {
    if (!widget.snap) return;
    final controller = widget.controller;
    if (controller.positions.length != 1) return;
    final pos = controller.position;
    if (!pos.hasContentDimensions || !pos.hasViewportDimension) return;
    final range = _collapseRange;
    final offsetFromMin = pos.pixels - pos.minScrollExtent;
    if (offsetFromMin <= 0 || offsetFromMin >= range) return;

    final velocity = _speedSignal?.current ?? 0;
    final projected = projectedEnd(
      from: offsetFromMin,
      speed: velocity,
      rate: decayRateFast,
    );
    final snappedFromMin = nearestPoint(projected, [0, range]);
    final target = (pos.minScrollExtent + snappedFromMin).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    if ((target - pos.pixels).abs() < 0.5) return;

    final isReduced =
        (_engine?.policy.isReduced ?? false) || reducedMotion(context);
    _snapping = true;
    scheduleMicrotask(() {
      if (!mounted || widget.controller.positions.length != 1) {
        _snapping = false;
        return;
      }
      if (isReduced) {
        widget.controller.jumpTo(target);
        _snapping = false;
      } else {
        widget.controller
            .animateTo(
              target,
              duration: widget.snapDuration,
              curve: Curves.easeOutCubic,
            )
            .whenComplete(() {
              _snapping = false;
            });
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerScroll);
    _teardownScroll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scroll = _scroll;
    final headerHeight = widget.expandedHeight - _collapseRange * _progress;
    final content = NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        final next = _readProgress();
        if (next != _progress && mounted) {
          setState(() => _progress = next);
        }
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: Stack(
          children: [
            Positioned.fill(
              top: widget.collapsedHeight,
              child: CustomScrollView(
                controller: widget.controller,
                physics: widget.physics,
                slivers: [
                  SliverToBoxAdapter(child: SizedBox(height: _collapseRange)),
                  ...widget.slivers,
                ],
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: headerHeight,
              child: widget.builder(context, _progress, _overscroll),
            ),
          ],
        ),
      ),
    );
    if (scroll == null) return content;
    return ScrollValueRefresh(scroll: [scroll], child: content);
  }
}
