import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' show FramePhase;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Call, Engine, EngineStats;

import 'stage.dart';

/// Compact performance overlay displaying rolling frame timings and live [EngineStats].
///
/// When [enabled] is false, returns [child] directly without registering a
/// [SchedulerBinding.addTimingsCallback] listener.
/// When [engine] is omitted, resolves the nearest [GerakStageScope] above this widget.
class GerakPerfOverlay extends StatefulWidget {
  /// The engine whose [Engine.stats] are displayed; defaults to [GerakStageScope.of].
  final Engine<Object?>? engine;

  /// Alignment of the overlay pill within the safe area.
  final AlignmentGeometry alignment;

  /// Padding around the overlay pill inside the safe area.
  final EdgeInsetsGeometry padding;

  /// Whether the overlay is shown and collecting frame timings.
  final bool enabled;

  /// The widget subtree below this overlay.
  final Widget child;

  /// Creates a [GerakPerfOverlay] wrapping [child].
  const GerakPerfOverlay({
    super.key,
    this.engine,
    this.alignment = Alignment.topRight,
    this.padding = const EdgeInsets.all(8),
    this.enabled = true,
    required this.child,
  });

  @override
  State<GerakPerfOverlay> createState() => _GerakPerfOverlayState();
}

class _GerakPerfOverlayState extends State<GerakPerfOverlay> {
  static const int _maxWindowFrames = 60;

  Engine<Object?>? _engine;
  void Function()? _unsubscribeCalls;
  bool _initialized = false;
  bool _timingsRegistered = false;
  bool _refreshScheduled = false;

  final Queue<FrameTiming> _window = Queue<FrameTiming>();
  double? _fps;
  double _worstUiMs = 0;
  double _worstGpuMs = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.enabled) return;
    final next = widget.engine ?? GerakStageScope.of(context).engine;
    _rebindEngine(next);
    _initialized = true;
    _syncRegistration();
  }

  @override
  void didUpdateWidget(GerakPerfOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.enabled && widget.enabled) {
      final next = widget.engine ?? GerakStageScope.of(context).engine;
      _rebindEngine(next);
      _initialized = true;
      _syncRegistration();
      return;
    }
    if (oldWidget.enabled && !widget.enabled) {
      _syncRegistration();
      return;
    }
    if (!widget.enabled || !_initialized) return;
    if (!identical(oldWidget.engine, widget.engine)) {
      final next = widget.engine ?? GerakStageScope.of(context).engine;
      _rebindEngine(next);
    }
  }

  @override
  void dispose() {
    if (_timingsRegistered) {
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
      _timingsRegistered = false;
    }
    _unsubscribeCalls?.call();
    _unsubscribeCalls = null;
    _engine = null;
    super.dispose();
  }

  void _rebindEngine(Engine<Object?> next) {
    if (identical(_engine, next)) return;
    _unsubscribeCalls?.call();
    _unsubscribeCalls = null;
    _engine = next;
    if (widget.enabled) {
      _unsubscribeCalls = next.onCall(_onEngineCall);
    }
  }

  void _syncRegistration() {
    if (widget.enabled) {
      if (!_timingsRegistered) {
        SchedulerBinding.instance.addTimingsCallback(_onTimings);
        _timingsRegistered = true;
      }
      if (_unsubscribeCalls == null && _engine != null) {
        _unsubscribeCalls = _engine!.onCall(_onEngineCall);
      }
    } else {
      if (_timingsRegistered) {
        SchedulerBinding.instance.removeTimingsCallback(_onTimings);
        _timingsRegistered = false;
      }
      _unsubscribeCalls?.call();
      _unsubscribeCalls = null;
      _window.clear();
      _fps = null;
      _worstUiMs = 0;
      _worstGpuMs = 0;
    }
  }

  void _onEngineCall(Call<Object?> _) {
    if (!mounted || !widget.enabled) return;
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    if (_refreshScheduled) return;
    _refreshScheduled = true;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      _refreshScheduled = false;
      setState(() {});
    } else {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _refreshScheduled = false;
        if (mounted && widget.enabled) {
          setState(() {});
        }
      });
    }
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!mounted || !widget.enabled || timings.isEmpty) return;
    for (final timing in timings) {
      _window.addLast(timing);
      if (_window.length > _maxWindowFrames) {
        _window.removeFirst();
      }
    }
    var worstUi = 0.0;
    var worstGpu = 0.0;
    for (final timing in _window) {
      worstUi = math.max(worstUi, timing.buildDuration.inMicroseconds / 1000.0);
      worstGpu = math.max(
        worstGpu,
        timing.rasterDuration.inMicroseconds / 1000.0,
      );
    }
    double? fps;
    if (_window.length >= 2) {
      final firstVsync = _window.first.timestampInMicroseconds(
        FramePhase.vsyncStart,
      );
      final lastVsync = _window.last.timestampInMicroseconds(
        FramePhase.vsyncStart,
      );
      final spanUs = lastVsync - firstVsync;
      if (spanUs > 0) {
        fps = (_window.length - 1) * 1e6 / spanUs;
      }
    }
    setState(() {
      _fps = fps;
      _worstUiMs = worstUi;
      _worstGpuMs = worstGpu;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final stats = _engine!.stats();
    return Stack(
      alignment: Alignment.topLeft,
      children: [
        widget.child,
        Positioned.fill(
          child: SafeArea(
            child: Align(
              alignment: widget.alignment,
              child: Padding(
                padding: widget.padding,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: _PerfPill(
                      fps: _fps,
                      worstUiMs: _worstUiMs,
                      worstGpuMs: _worstGpuMs,
                      stats: stats,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PerfPill extends StatelessWidget {
  final double? fps;
  final double worstUiMs;
  final double worstGpuMs;
  final EngineStats stats;

  const _PerfPill({
    required this.fps,
    required this.worstUiMs,
    required this.worstGpuMs,
    required this.stats,
  });

  @override
  Widget build(BuildContext context) {
    final fpsLabel = fps != null ? '${fps!.toStringAsFixed(0)} fps' : '-- fps';
    final text =
        '$fpsLabel  ui ${worstUiMs.toStringAsFixed(1)}ms  gpu ${worstGpuMs.toStringAsFixed(1)}ms\n'
        'awake ${stats.awakeElements}/${stats.totalElements}'
        '  runs ${stats.activeRuns}'
        '  writes ${stats.writesLastTick}';

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xCC0D1321),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x33E8F5E9)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 10,
              height: 1.3,
              color: Color(0xFFE8F5E9),
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}
