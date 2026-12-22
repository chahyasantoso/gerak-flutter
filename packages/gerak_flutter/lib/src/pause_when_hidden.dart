import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show PausableTime;

enum _HideReason { tickerDisabled, routeCovered, scrolledOut, appBackgrounded }

/// Pauses one or more [PausableTime] signals while its subtree is hidden from
/// the user and resumes only the ones it paused when visibility returns or the
/// widget leaves the tree.
///
/// Visibility is tracked without per-frame polling across four signals:
/// - Ambient [TickerMode] disabled.
/// - Enclosing [ModalRoute.secondaryAnimation] reaching `>= 1.0` (including
///   non-opaque covering routes such as `GerakPageRoute(opaque: false)`).
/// - Visible fraction inside an enclosing [Scrollable] dropping below
///   [minVisibleFraction].
/// - Application lifecycle entering a non-resumed [AppLifecycleState].
///
/// Any [PausableTime] already paused by the application remains paused across
/// hide/show transitions and widget disposal.
class PauseWhenHidden extends StatefulWidget {
  /// A single pausable time governed by this widget.
  ///
  /// Exactly one of [time] or [times] must be provided.
  final PausableTime? time;

  /// Multiple pausable times governed by this widget.
  ///
  /// Exactly one of [time] or [times] must be provided.
  final List<PausableTime>? times;

  /// Minimum visible fraction of [child] within its enclosing viewport required
  /// to keep bound times running. Must be finite and in `(0, 1]`.
  final double minVisibleFraction;

  /// The widget subtree observed for visibility.
  final Widget child;

  /// Creates a [PauseWhenHidden] that pauses [time] or [times] when [child] is
  /// hidden.
  PauseWhenHidden({
    super.key,
    this.time,
    this.times,
    this.minVisibleFraction = 0.01,
    required this.child,
  }) {
    if ((time == null) == (times == null)) {
      throw ArgumentError('Provide exactly one of `time` or `times`.');
    }
    if (!minVisibleFraction.isFinite ||
        minVisibleFraction <= 0 ||
        minVisibleFraction > 1) {
      throw ArgumentError.value(
        minVisibleFraction,
        'minVisibleFraction',
        'Must be finite and in (0, 1].',
      );
    }
  }

  @override
  State<PauseWhenHidden> createState() => _PauseWhenHiddenState();
}

class _PauseWhenHiddenState extends State<PauseWhenHidden>
    with WidgetsBindingObserver {
  static const double _routeCoveredEpsilon = 1e-6;

  final Set<_HideReason> _reasons = {};
  final Set<PausableTime> _pausedByWidget = {};

  Animation<double>? _secondaryAnimation;
  ScrollPosition? _scrollPosition;
  bool _viewportCheckScheduled = false;

  static bool _isBackgroundLifecycleState(AppLifecycleState state) =>
      switch (state) {
        AppLifecycleState.resumed => false,
        AppLifecycleState.inactive ||
        AppLifecycleState.hidden ||
        AppLifecycleState.paused ||
        AppLifecycleState.detached => true,
      };

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    final initialState = binding.lifecycleState;
    if (initialState != null) {
      _setReason(
        _HideReason.appBackgrounded,
        _isBackgroundLifecycleState(initialState),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setReason(
      _HideReason.tickerDisabled,
      !TickerMode.valuesOf(context).enabled,
    );
    _attachSecondaryAnimation(ModalRoute.of(context)?.secondaryAnimation);
    _attachScrollPosition(Scrollable.maybeOf(context)?.position);
    _scheduleViewportCheck();
    _sync();
  }

  @override
  void didUpdateWidget(PauseWhenHidden oldWidget) {
    super.didUpdateWidget(oldWidget);
    _releaseRemovedTimes();
    _sync();
    _scheduleViewportCheck();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _setReason(_HideReason.appBackgrounded, _isBackgroundLifecycleState(state));
  }

  @override
  void didChangeMetrics() {
    _scheduleViewportCheck();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _secondaryAnimation?.removeListener(_onSecondaryAnimationChanged);
    _secondaryAnimation = null;
    _scrollPosition?.removeListener(_onScrollChanged);
    _scrollPosition = null;
    _resumePausedByWidget();
    super.dispose();
  }

  void _attachSecondaryAnimation(Animation<double>? animation) {
    if (!identical(_secondaryAnimation, animation)) {
      _secondaryAnimation?.removeListener(_onSecondaryAnimationChanged);
      _secondaryAnimation = animation;
      _secondaryAnimation?.addListener(_onSecondaryAnimationChanged);
    }
    _updateRouteCovered();
  }

  void _onSecondaryAnimationChanged() {
    if (!mounted) return;
    _updateRouteCovered();
  }

  void _updateRouteCovered() {
    final animation = _secondaryAnimation;
    final covered =
        animation != null && animation.value >= 1.0 - _routeCoveredEpsilon;
    _setReason(_HideReason.routeCovered, covered);
  }

  void _attachScrollPosition(ScrollPosition? position) {
    if (!identical(_scrollPosition, position)) {
      _scrollPosition?.removeListener(_onScrollChanged);
      _scrollPosition = position;
      _scrollPosition?.addListener(_onScrollChanged);
    }
  }

  void _onScrollChanged() {
    _scheduleViewportCheck();
  }

  void _scheduleViewportCheck() {
    if (_viewportCheckScheduled || !mounted) return;
    _viewportCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewportCheckScheduled = false;
      _evaluateViewportVisibility();
    });
  }

  void _evaluateViewportVisibility() {
    if (!mounted) return;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return;
    }

    final Object? viewport = RenderAbstractViewport.maybeOf(renderObject);
    if (viewport == null) {
      _setReason(_HideReason.scrolledOut, false);
      return;
    }
    if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) {
      return;
    }

    final childSize = renderObject.size;
    final childArea = childSize.width * childSize.height;
    if (childArea <= 0) {
      _setReason(_HideReason.scrolledOut, false);
      return;
    }

    final childRect = MatrixUtils.transformRect(
      renderObject.getTransformTo(viewport),
      Offset.zero & childSize,
    );
    final viewportRect = Offset.zero & viewport.size;
    final overlap = childRect.intersect(viewportRect);
    final fraction = (overlap.width <= 0 || overlap.height <= 0)
        ? 0.0
        : (overlap.width * overlap.height) / childArea;
    _setReason(_HideReason.scrolledOut, fraction < widget.minVisibleFraction);
  }

  void _setReason(_HideReason reason, bool active) {
    final changed = active ? _reasons.add(reason) : _reasons.remove(reason);
    if (changed) {
      _sync();
    }
  }

  void _sync() {
    if (_reasons.isEmpty) {
      _resumePausedByWidget();
    } else {
      _pauseRunningTimes();
    }
  }

  void _forEachBoundTime(void Function(PausableTime time) visit) {
    final single = widget.time;
    if (single != null) {
      visit(single);
      return;
    }
    for (final time in widget.times!) {
      visit(time);
    }
  }

  void _pauseRunningTimes() {
    _forEachBoundTime((time) {
      if (time.running) {
        time.pause();
        _pausedByWidget.add(time);
      }
    });
  }

  void _releaseRemovedTimes() {
    if (_pausedByWidget.isEmpty) return;
    final activeTimes = <PausableTime>{};
    _forEachBoundTime(activeTimes.add);
    final removed = [
      for (final time in _pausedByWidget)
        if (!activeTimes.contains(time)) time,
    ];
    for (final time in removed) {
      _pausedByWidget.remove(time);
      time.resume();
    }
  }

  void _resumePausedByWidget() {
    if (_pausedByWidget.isEmpty) return;
    final toResume = _pausedByWidget.toList(growable: false);
    _pausedByWidget.clear();
    for (final time in toResume) {
      time.resume();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
