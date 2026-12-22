import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;

import 'clock.dart';
import 'morph_box.dart';
import 'scrubber.dart';
import 'stage.dart';
import 'widget.dart';

/// Slow-motion playback speeds supported by [GerakInspector].
enum InspectorSpeed {
  /// Real-time playback (`timeDilation == 1.0`).
  x1(1.0, '1×'),

  /// Quarter-speed playback (`timeDilation == 4.0`).
  x025(4.0, '0.25×'),

  /// Tenth-speed playback (`timeDilation == 10.0`).
  x01(10.0, '0.1×');

  /// The Flutter [timeDilation] factor applied for this speed.
  final double timeDilation;

  /// Human-readable toolbar label for this speed.
  final String label;

  const InspectorSpeed(this.timeDilation, this.label);
}

/// Current playback mode of [GerakInspector]: live or frozen with a scrubbable snapshot buffer.
sealed class InspectorPlayback {
  /// Creates an [InspectorPlayback] state.
  const InspectorPlayback();
}

/// Live playback: the engine ticks normally while rolling pose snapshots are recorded.
final class LivePlayback extends InspectorPlayback {
  /// Creates a live playback state.
  const LivePlayback();

  @override
  bool operator ==(Object other) => other is LivePlayback;

  @override
  int get hashCode => (LivePlayback).hashCode;

  @override
  String toString() => 'LivePlayback()';
}

/// Frozen playback: the engine is frozen (`debugFrozen == true`) and recorded pose snapshots can
/// be scrubbed across `[0, durationMs]`.
final class FrozenPlayback extends InspectorPlayback {
  /// Total duration of the captured rolling snapshot buffer in ms.
  final double durationMs;

  /// Current scrub cursor position in `[0, durationMs]`.
  final double cursorMs;

  /// Creates a frozen playback state with [durationMs] and [cursorMs].
  const FrozenPlayback({required this.durationMs, required this.cursorMs});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FrozenPlayback &&
          other.durationMs == durationMs &&
          other.cursorMs == cursorMs;

  @override
  int get hashCode => Object.hash(durationMs, cursorMs);

  @override
  String toString() =>
      'FrozenPlayback(durationMs: $durationMs, cursorMs: $cursorMs)';
}

/// A widgets-only live motion inspector overlay providing slow-motion speed toggles,
/// tap-to-inspect node diagnostics, and safe freeze-and-scrub over a rolling pose snapshot buffer.
class GerakInspector extends StatefulWidget {
  /// The engine to inspect and freeze. When omitted, reads from the nearest [GerakStageScope].
  final Engine<Object?>? engine;

  /// Optional clock used to play back the frozen snapshot timeline in [Scrubber].
  /// When omitted, an internal [FrameClock] is owned by this inspector and stopped on dispose.
  final Clock? clock;

  /// Whether the inspector overlay is active. Defaults to [kDebugMode].
  ///
  /// When `false`, returns [child] directly without registering tickers, changing [timeDilation],
  /// or freezing [engine].
  final bool enabled;

  /// Rolling pose snapshot buffer duration in ms used when freezing. Defaults to `3000`.
  /// Must be finite and greater than `0`.
  final double bufferMs;

  /// The application widget tree inspected by this overlay.
  final Widget child;

  /// Creates a [GerakInspector] wrapping [child].
  GerakInspector({
    super.key,
    this.engine,
    this.clock,
    this.enabled = kDebugMode,
    this.bufferMs = 3000,
    required this.child,
  }) {
    if (!bufferMs.isFinite || bufferMs <= 0) {
      throw ArgumentError.value(
        bufferMs,
        'bufferMs',
        'must be finite and greater than 0',
      );
    }
  }

  @override
  State<GerakInspector> createState() => _GerakInspectorState();
}

final class _PoseSnapshot {
  final double timeMs;
  final Map<GerakNode, Pose> poses;

  const _PoseSnapshot(this.timeMs, this.poses);
}

final class _GerakInspectorState extends State<GerakInspector>
    with SingleTickerProviderStateMixin {
  static const _surface = Color(0xE6141418);
  static const _border = Color(0xFF2E323C);
  static const _activeFill = Color(0xFF2563EB);
  static const _freezeFill = Color(0xFFDC2626);
  static const _ink = Color(0xFFF8FAFC);
  static const _muted = Color(0xFF94A3B8);
  static const _accent = Color(0xFF38BDF8);

  static const _buttonText = TextStyle(
    decoration: TextDecoration.none,
    fontFamily: 'monospace',
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.1,
    color: _ink,
  );

  static const _titleText = TextStyle(
    decoration: TextDecoration.none,
    fontFamily: 'monospace',
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 1.2,
    color: _ink,
  );

  static const _sectionText = TextStyle(
    decoration: TextDecoration.none,
    fontFamily: 'monospace',
    fontSize: 10,
    fontWeight: FontWeight.w700,
    height: 1.2,
    color: _accent,
  );

  static const _bodyText = TextStyle(
    decoration: TextDecoration.none,
    fontFamily: 'monospace',
    fontSize: 11,
    fontWeight: FontWeight.w400,
    height: 1.35,
    color: _ink,
  );

  static const _mutedText = TextStyle(
    decoration: TextDecoration.none,
    fontFamily: 'monospace',
    fontSize: 11,
    fontWeight: FontWeight.w400,
    height: 1.35,
    color: _muted,
  );

  final GlobalKey _contentKey = GlobalKey();
  Engine<Object?>? _engine;
  bool _initialized = false;
  bool _active = false;
  double _savedTimeDilation = 1.0;
  InspectorSpeed _speed = InspectorSpeed.x1;
  InspectorPlayback _playback = const LivePlayback();
  bool _pickMode = false;
  GerakNode? _selectedNode;

  Ticker? _ticker;
  double _elapsedOffsetMs = 0;
  double _lastSampleMs = 0;
  final List<_PoseSnapshot> _buffer = [];
  final Map<GerakNode, Pose> _preFreezePoses = {};

  FrameClock? _ownedClock;
  WidgetWriter? _scrubWriter;
  _SnapshotTimeline? _frozenTimeline;
  void Function()? _frozenTimelineOff;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.enabled) return;
    if (!_initialized) {
      final resolved = widget.engine ?? GerakStageScope.of(context).engine;
      _engine = resolved;
      _initialized = true;
      _activate();
      return;
    }
    if (widget.engine == null) {
      final next = GerakStageScope.of(context).engine;
      if (!identical(next, _engine)) {
        _switchEngine(next);
      }
    }
  }

  @override
  void didUpdateWidget(GerakInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.enabled && widget.enabled) {
      final next = widget.engine ?? GerakStageScope.of(context).engine;
      if (_initialized) {
        if (!identical(next, _engine)) {
          _switchEngine(next);
        }
      } else {
        _engine = next;
        _initialized = true;
      }
      _activate();
      return;
    }
    if (!_initialized) return;
    if (oldWidget.enabled && !widget.enabled) {
      _deactivate();
      return;
    }
    if (!widget.enabled) return;
    if (!identical(oldWidget.engine, widget.engine)) {
      final next = widget.engine ?? GerakStageScope.of(context).engine;
      if (!identical(next, _engine)) {
        _switchEngine(next);
      }
    }
    if (oldWidget.bufferMs != widget.bufferMs) {
      _pruneBuffer(_lastSampleMs);
    }
    if (oldWidget.clock == null &&
        widget.clock != null &&
        _frozenTimeline == null) {
      _ownedClock?.stop();
      _ownedClock = null;
    }
  }

  @override
  void dispose() {
    _deactivate();
    _ticker?.dispose();
    _ticker = null;
    super.dispose();
  }

  void _activate() {
    if (_active) return;
    _active = true;
    _savedTimeDilation = timeDilation;
    _speed = InspectorSpeed.x1;
    _playback = const LivePlayback();
    _pickMode = false;
    _elapsedOffsetMs = 0;
    _lastSampleMs = 0;
    _buffer.clear();
    _recordSnapshot(0);
    final ticker = _ticker ??= createTicker(_onTick);
    if (!ticker.isActive) {
      ticker.start();
    }
  }

  void _deactivate() {
    if (!_active) return;
    _active = false;
    switch (_playback) {
      case LivePlayback():
        break;
      case FrozenPlayback():
        _resume(notify: false);
    }
    timeDilation = _savedTimeDilation;
    _speed = InspectorSpeed.x1;
    _pickMode = false;
    _selectedNode = null;
    _buffer.clear();
    _preFreezePoses.clear();
    _elapsedOffsetMs = 0;
    _lastSampleMs = 0;
    if (_ticker != null && _ticker!.isActive) {
      _ticker!.stop();
    }
    _ownedClock?.stop();
    _ownedClock = null;
  }

  void _switchEngine(Engine<Object?> nextEngine) {
    switch (_playback) {
      case LivePlayback():
        break;
      case FrozenPlayback():
        _resume(notify: false);
    }
    _engine = nextEngine;
    _selectedNode = null;
    _pickMode = false;
    _buffer.clear();
    _elapsedOffsetMs = 0;
    _lastSampleMs = 0;
    if (_active) {
      _recordSnapshot(0);
    }
  }

  Clock _playbackClock() {
    final injected = widget.clock;
    if (injected != null) return injected;
    return _ownedClock ??= FrameClock();
  }

  void _onTick(Duration elapsed) {
    if (!_active) return;
    switch (_playback) {
      case FrozenPlayback():
        return;
      case LivePlayback():
        final nowMs = _elapsedOffsetMs + elapsed.inMicroseconds / 1000.0;
        _lastSampleMs = nowMs;
        _recordSnapshot(nowMs);
        if (_selectedNode != null && mounted) {
          setState(() {});
        }
    }
  }

  _PoseSnapshot _captureSnapshot(double timeMs) {
    final engine = _engine;
    if (engine == null || engine.disposed) {
      return _PoseSnapshot(timeMs, const {});
    }
    final poses = <GerakNode, Pose>{};
    for (final info in engine.inspectAll()) {
      final node = info.node;
      if (node is GerakNode) {
        poses[node] = Map<String, double>.of(info.pose);
      }
    }
    return _PoseSnapshot(timeMs, poses);
  }

  void _recordSnapshot(double nowMs) {
    final snapshot = _captureSnapshot(nowMs);
    if (_buffer.isNotEmpty && _buffer.last.timeMs == nowMs) {
      _buffer[_buffer.length - 1] = snapshot;
    } else {
      _buffer.add(snapshot);
    }
    _pruneBuffer(nowMs);
  }

  void _pruneBuffer(double nowMs) {
    final cutoff = nowMs - widget.bufferMs;
    var removeCount = 0;
    while (removeCount < _buffer.length &&
        _buffer[removeCount].timeMs < cutoff) {
      removeCount += 1;
    }
    if (removeCount > 0) {
      _buffer.removeRange(0, removeCount);
    }
  }

  void _selectSpeed(InspectorSpeed next) {
    final dilation = switch (next) {
      InspectorSpeed.x1 => InspectorSpeed.x1.timeDilation,
      InspectorSpeed.x025 => InspectorSpeed.x025.timeDilation,
      InspectorSpeed.x01 => InspectorSpeed.x01.timeDilation,
    };
    timeDilation = dilation;
    setState(() => _speed = next);
  }

  void _togglePickMode() {
    setState(() => _pickMode = !_pickMode);
  }

  void _toggleFreeze() {
    switch (_playback) {
      case LivePlayback():
        _freeze();
      case FrozenPlayback():
        _resume(notify: true);
    }
  }

  void _freeze() {
    final engine = _engine;
    if (engine == null || engine.disposed) return;

    if (_buffer.isEmpty) {
      _recordSnapshot(_lastSampleMs);
    }

    _preFreezePoses.clear();
    for (final info in engine.inspectAll()) {
      final node = info.node;
      if (node is GerakNode && node.state != NodeState.removed) {
        _preFreezePoses[node] = Map<String, double>.of(info.pose);
      }
    }

    engine.debugFrozen = true;

    if (_ticker != null && _ticker!.isActive) {
      _ticker!.stop();
      _elapsedOffsetMs = _lastSampleMs;
    }

    final writer = WidgetWriter();
    final timeline = _SnapshotTimeline(
      clock: _playbackClock(),
      writer: writer,
      engine: engine,
      snapshots: List<_PoseSnapshot>.of(_buffer),
    );

    _scrubWriter = writer;
    _frozenTimeline = timeline;
    _frozenTimelineOff = timeline.onTime((cursorMs) {
      if (!mounted) return;
      setState(() {
        _playback = FrozenPlayback(durationMs: timeline.ms, cursorMs: cursorMs);
      });
    });

    setState(() {
      _playback = FrozenPlayback(
        durationMs: timeline.ms,
        cursorMs: timeline.time,
      );
    });
  }

  void _resume({required bool notify}) {
    final timeline = _frozenTimeline;
    final writer = _scrubWriter;
    _frozenTimelineOff?.call();
    _frozenTimelineOff = null;
    _frozenTimeline = null;
    _scrubWriter = null;

    timeline?.dispose();

    final engine = _engine;
    if (writer != null && !writer.disposed) {
      if (engine != null && !engine.disposed) {
        for (final MapEntry(key: node, value: pose)
            in _preFreezePoses.entries) {
          if (engine.inspectNode(node) != null &&
              node.state != NodeState.removed) {
            writer.write(node, pose);
          }
        }
        writer.flush();
      }
      writer.dispose();
    }
    _preFreezePoses.clear();

    if (widget.clock != null) {
      _ownedClock?.stop();
      _ownedClock = null;
    }

    if (engine != null && !engine.disposed) {
      engine.debugFrozen = false;
    }

    _playback = const LivePlayback();
    if (_active && _ticker != null && !_ticker!.isActive) {
      _ticker!.start();
    }
    if (notify && mounted) {
      setState(() {});
    }
  }

  void _pickAt(TapUpDetails details) {
    final root = _contentKey.currentContext;
    GerakNode? hit;
    if (root != null) {
      final position = details.globalPosition;
      void visit(Element element) {
        if (!element.mounted) return;
        final w = element.widget;
        if (w is Moved && !w.mirror && w.node.state.isShown) {
          final box = _movedHitBox(element);
          if (box != null) {
            final rect = MatrixUtils.transformRect(
              box.getTransformTo(null),
              Offset.zero & box.size,
            );
            if (rect.contains(position)) {
              hit = w.node;
            }
          }
        } else if (w is MorphBox && w.node.state.isShown) {
          final render = element.renderObject;
          if (render is RenderBox && render.attached && render.hasSize) {
            final localRect =
                morphBoxBoundsOf(render)?.rect ?? (Offset.zero & render.size);
            final rect = MatrixUtils.transformRect(
              render.getTransformTo(null),
              localRect,
            );
            if (rect.contains(position)) {
              hit = w.node;
            }
          }
        }
        element.visitChildElements(visit);
      }

      root.visitChildElements(visit);
    }
    setState(() {
      _pickMode = false;
      _selectedNode = hit;
    });
  }

  static RenderBox? _movedHitBox(Element movedElement) {
    var render = movedElement.renderObject;
    while (render != null &&
        (isLayoutProbe(render) ||
            isMovedInteraction(render) ||
            render is RenderTransform ||
            render is RenderOpacity ||
            render is RenderOffstage)) {
      final child = (render as RenderObjectWithChildMixin<RenderObject>).child;
      if (child == null) break;
      final isOffstage = render is RenderOffstage;
      render = child;
      if (isOffstage) break;
    }
    return render is RenderBox && render.attached && render.hasSize
        ? render
        : null;
  }

  static ValueKey<String> _speedKey(InspectorSpeed speed) => switch (speed) {
    InspectorSpeed.x1 => const ValueKey('gerak inspector speed 1x'),
    InspectorSpeed.x025 => const ValueKey('gerak inspector speed 0.25x'),
    InspectorSpeed.x01 => const ValueKey('gerak inspector speed 0.1x'),
  };

  static String _speedSemantics(InspectorSpeed speed) => switch (speed) {
    InspectorSpeed.x1 => 'Speed 1x',
    InspectorSpeed.x025 => 'Speed 0.25x',
    InspectorSpeed.x01 => 'Speed 0.1x',
  };

  static String _formatNumber(double value) {
    if (!value.isFinite) return value.toString();
    if (value == 0 || value.abs() < 0.005) return '0';
    final fixed = value.toStringAsFixed(2);
    return fixed
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  static String _formatPose(Pose pose, {String suffix = ''}) {
    if (pose.isEmpty) return 'none';
    final keys = pose.keys.toList()..sort();
    return [for (final key in keys) '$key: ${_formatNumber(pose[key]!)}$suffix']
        .join(', ');
  }

  Widget _buildButton({
    required Key key,
    required String label,
    required String semanticsLabel,
    required bool active,
    Color activeColor = _activeFill,
    required VoidCallback onTap,
  }) => Semantics(
    button: true,
    label: semanticsLabel,
    toggled: active,
    excludeSemantics: true,
    child: GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: active ? activeColor : const Color(0xFF1E222B),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: active ? activeColor : _border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          child: Text(label, style: _buttonText),
        ),
      ),
    ),
  );

  Widget _buildToolbar() {
    final (freezeLabel, freezeSemantics, isFrozen) = switch (_playback) {
      LivePlayback() => ('Freeze', 'Freeze playback', false),
      FrozenPlayback() => ('Resume', 'Resume playback', true),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final speed in InspectorSpeed.values)
              _buildButton(
                key: _speedKey(speed),
                label: speed.label,
                semanticsLabel: _speedSemantics(speed),
                active: _speed == speed,
                onTap: () => _selectSpeed(speed),
              ),
            _buildButton(
              key: const ValueKey('gerak inspector pick'),
              label: 'Inspect',
              semanticsLabel: 'Inspect node',
              active: _pickMode,
              onTap: _togglePickMode,
            ),
            _buildButton(
              key: const ValueKey('gerak inspector freeze'),
              label: freezeLabel,
              semanticsLabel: freezeSemantics,
              active: isFrozen,
              activeColor: _freezeFill,
              onTap: _toggleFreeze,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInspectionPanel(GerakNode node) {
    final engine = _engine;
    final info = (engine != null && !engine.disposed)
        ? engine.inspectNode(node)
        : null;
    final nodeLabel = node.name.isEmpty ? 'node' : node.name;
    final stateLabel = switch (info) {
      null => 'removed',
      ElementInspection(leaving: true) => 'leaving',
      ElementInspection(awake: true) => 'awake',
      ElementInspection() => 'sleeping',
    };

    return DecoratedBox(
      key: const ValueKey('gerak inspector panel'),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(nodeLabel, style: _titleText),
                          Text(stateLabel, style: _mutedText),
                        ],
                      ),
                    ),
                    _buildButton(
                      key: const ValueKey('gerak inspector close'),
                      label: '×',
                      semanticsLabel: 'Close inspector panel',
                      active: false,
                      onTap: () => setState(() => _selectedNode = null),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (info == null)
                  const Text('Node not attached to engine', style: _mutedText)
                else ...[
                  const Text('Pose', style: _sectionText),
                  Text(_formatPose(info.pose), style: _bodyText),
                  const SizedBox(height: 4),
                  const Text('Speeds', style: _sectionText),
                  Text(
                    _formatPose(info.speeds, suffix: '/s'),
                    style: _bodyText,
                  ),
                  const SizedBox(height: 4),
                  const Text('Lanes', style: _sectionText),
                  if (info.lanes.isEmpty)
                    const Text('none', style: _mutedText)
                  else
                    for (final lane in info.lanes)
                      Text(_formatLane(lane), style: _bodyText),
                  const SizedBox(height: 4),
                  const Text('Runs', style: _sectionText),
                  if (info.runs.isEmpty)
                    const Text('none', style: _mutedText)
                  else
                    for (final run in info.runs)
                      Text(_formatRun(run), style: _bodyText),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatLane(LaneInfo lane) {
    final name = lane.name.isEmpty ? '(exit)' : lane.name;
    final mode = switch (lane.mode) {
      LaneMode.replace => 'replace',
      LaneMode.add => 'add',
    };
    return '$name · $mode · w=${_formatNumber(lane.weight)}';
  }

  static String _formatRun(RunInfo run) {
    final lane = run.lane.isEmpty ? '(exit)' : run.lane;
    final status = switch (run.state) {
      RunStatus.waiting => 'waiting',
      RunStatus.running => 'running',
      RunStatus.ended => 'ended',
      RunStatus.stopped => 'stopped',
    };
    return '$lane · ${run.move} · $status';
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    if (!_initialized) {
      _engine = widget.engine ?? GerakStageScope.of(context).engine;
      _initialized = true;
      _activate();
    }

    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final scrubber = switch (_playback) {
      LivePlayback() => null,
      FrozenPlayback() =>
        _frozenTimeline != null ? Scrubber(timeline: _frozenTimeline!) : null,
    };

    return Stack(
      fit: StackFit.passthrough,
      alignment: Alignment.topLeft,
      children: [
        KeyedSubtree(key: _contentKey, child: widget.child),
        if (_pickMode)
          Positioned.fill(
            child: GestureDetector(
              key: const ValueKey('gerak inspector picker'),
              behavior: HitTestBehavior.opaque,
              onTapUp: _pickAt,
              child: const ColoredBox(color: Color(0x1F38BDF8)),
            ),
          ),
        Positioned(
          top: 8,
          left: 8,
          right: 8,
          child: SafeArea(
            bottom: false,
            child: Directionality(
              textDirection: textDirection,
              child: Align(
                alignment: Alignment.topRight,
                child: _buildToolbar(),
              ),
            ),
          ),
        ),
        if (_selectedNode != null || scrubber != null)
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: SafeArea(
              top: false,
              child: Directionality(
                textDirection: textDirection,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_selectedNode case final node?)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: scrubber != null ? 8 : 0,
                        ),
                        child: _buildInspectionPanel(node),
                      ),
                    ?scrubber,
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A safe, replay-free [Timeline] backed by normalized rolling [_PoseSnapshot]s.
///
/// Interpolates numeric pose keys linearly between bounding snapshots and writes only to
/// [GerakNode]s that are still live in [_engine]. Never calls `detach` on live application nodes.
final class _SnapshotTimeline implements Timeline {
  final Clock _clock;
  final WidgetWriter _writer;
  final Engine<Object?> _engine;
  @override
  final double ms;
  final List<_PoseSnapshot> _snapshots;

  final Map<GerakNode, Pose> _lastPoses = {};
  final Set<void Function(double)> _listeners = {};
  double _time;
  bool _playing = false;
  bool _disposed = false;
  bool _scheduled = false;
  double _anchorNow = 0;
  double _anchorScene = 0;

  factory _SnapshotTimeline({
    required Clock clock,
    required WidgetWriter writer,
    required Engine<Object?> engine,
    required List<_PoseSnapshot> snapshots,
  }) {
    final normalized = _normalize(snapshots);
    return _SnapshotTimeline._(
      clock,
      writer,
      engine,
      normalized.ms,
      normalized.snapshots,
    );
  }

  _SnapshotTimeline._(
    this._clock,
    this._writer,
    this._engine,
    this.ms,
    this._snapshots,
  ) : _time = ms {
    final initial = _interpolateAt(_time);
    for (final MapEntry(key: node, value: pose) in initial.entries) {
      if (_isLive(node)) {
        _lastPoses[node] = Map<String, double>.of(pose);
      }
    }
  }

  static ({double ms, List<_PoseSnapshot> snapshots}) _normalize(
    List<_PoseSnapshot> raw,
  ) {
    if (raw.isEmpty) {
      return (ms: 1.0, snapshots: const []);
    }
    final first = raw.first.timeMs;
    final last = raw.last.timeMs;
    final ms = math.max(1.0, last - first);
    final normalized = [
      for (final snap in raw)
        _PoseSnapshot((snap.timeMs - first).clamp(0.0, ms), snap.poses),
    ];
    return (ms: ms, snapshots: normalized);
  }

  @override
  double get time => _time;

  @override
  bool get playing => _playing;

  bool _isLive(GerakNode node) =>
      !_engine.disposed &&
      _engine.inspectNode(node) != null &&
      node.state != NodeState.removed;

  void _notify() {
    for (final listener in [..._listeners]) {
      if (_listeners.contains(listener)) listener(_time);
    }
  }

  void _show(double target) {
    final interpolated = _interpolateAt(target);
    _lastPoses.clear();
    var dirty = false;
    for (final MapEntry(key: node, value: pose) in interpolated.entries) {
      if (_isLive(node) && !_writer.disposed) {
        _lastPoses[node] = Map<String, double>.of(pose);
        _writer.write(node, pose);
        dirty = true;
      }
    }
    if (dirty && !_writer.disposed) {
      _writer.flush();
    }
    _time = target;
    _notify();
  }

  Map<GerakNode, Pose> _interpolateAt(double target) {
    if (_snapshots.isEmpty) return const {};
    if (_snapshots.length == 1 || target <= _snapshots.first.timeMs) {
      return _clonePoses(_snapshots.first.poses);
    }
    if (target >= _snapshots.last.timeMs) {
      return _clonePoses(_snapshots.last.poses);
    }

    var low = 0;
    var high = _snapshots.length - 1;
    while (low + 1 < high) {
      final mid = (low + high) >> 1;
      if (_snapshots[mid].timeMs <= target) {
        low = mid;
      } else {
        high = mid;
      }
    }

    final before = _snapshots[low];
    final after = _snapshots[high];
    final span = after.timeMs - before.timeMs;
    if (span <= 0) {
      return _clonePoses(after.poses);
    }
    final alpha = ((target - before.timeMs) / span).clamp(0.0, 1.0);
    final result = <GerakNode, Pose>{};
    final nodes = <GerakNode>{...before.poses.keys, ...after.poses.keys};
    for (final node in nodes) {
      final poseA = before.poses[node];
      final poseB = after.poses[node];
      if (poseA != null && poseB != null) {
        final keys = <String>{...poseA.keys, ...poseB.keys};
        final interpolated = <String, double>{};
        for (final key in keys) {
          final a = poseA[key];
          final b = poseB[key];
          if (a != null && b != null) {
            interpolated[key] = a + (b - a) * alpha;
          } else if (a != null) {
            interpolated[key] = a;
          } else if (b != null) {
            interpolated[key] = b;
          }
        }
        result[node] = interpolated;
      } else if (poseA != null) {
        result[node] = Map<String, double>.of(poseA);
      } else if (poseB != null) {
        result[node] = Map<String, double>.of(poseB);
      }
    }
    return result;
  }

  static Map<GerakNode, Pose> _clonePoses(Map<GerakNode, Pose> source) => {
    for (final MapEntry(key: node, value: pose) in source.entries)
      node: Map<String, double>.of(pose),
  };

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    _clock.schedule(_onTick);
  }

  void _onTick() {
    _scheduled = false;
    if (_disposed || !_playing) return;
    final raw = _anchorScene + (_clock.now() - _anchorNow);
    if (raw >= ms) {
      _playing = false;
      _show(ms);
      return;
    }
    _schedule();
    _show(raw);
  }

  @override
  void play() {
    if (_disposed) throw StateError('gerak: timeline used after dispose');
    if (_playing) return;
    if (_time >= ms) _show(0);
    _playing = true;
    _anchorNow = _clock.now();
    _anchorScene = _time;
    _schedule();
    _notify();
  }

  @override
  void pause() {
    if (_disposed) return;
    _playing = false;
    _notify();
  }

  @override
  void seek(double target) {
    if (_disposed) throw StateError('gerak: timeline used after dispose');
    if (!target.isFinite) {
      throw RangeError('gerak: timeline seek time must be finite, got $target');
    }
    final clamped = target.clamp(0.0, ms);
    _anchorNow = _clock.now();
    _anchorScene = clamped;
    _show(clamped);
  }

  @override
  void Function() onTime(void Function(double time) listener) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

  @override
  Map<String, Pose> poses() {
    final counts = <String, int>{};
    final out = <String, Pose>{};
    for (final MapEntry(key: node, value: pose) in _lastPoses.entries) {
      final base = node.name.isEmpty ? 'node' : node.name;
      final count = (counts[base] ?? 0) + 1;
      counts[base] = count;
      out['$base#$count'] = Map<String, double>.of(pose);
    }
    return out;
  }

  @override
  List<String> cuts() => const <String>[];

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _playing = false;
    _listeners.clear();
  }
}
