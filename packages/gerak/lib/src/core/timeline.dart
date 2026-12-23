import '../moves/math/numbers.dart';
import 'engine.dart';
import 'manual_clock.dart';
import 'types.dart';

/// A seekable, playable, loopable scene, built on a scene clock of its own.
abstract interface class Timeline {
  /// The scene's length in ms.
  double get ms;

  /// Scene time now shown, from 0 to [ms].
  double get time;

  /// Whether the timeline is playing.
  bool get playing;

  /// Plays from [time] on the page clock; from 0 again when a timeline without loop is at its end.
  void play();

  /// Stops playing and holds the scene time now shown.
  void pause();

  /// Shows scene time [time], clamped to 0..[ms]. Seeking back builds the scene again from 0.
  void seek(double time);

  /// Calls [listener] with the scene time after each show, play and pause; returns a function that
  /// stops it.
  void Function() onTime(void Function(double time) listener);

  /// The last pose of each node the current build wrote, keyed `label#n` by [createTimeline]'s
  /// `label`, `#n` counting same labels in the order the build first wrote them.
  Map<String, Pose> poses();

  /// The keys of [poses] whose nodes were cut at scene time 0.
  List<String> cuts();

  /// Stops playing and takes every kept node out for good. The writer itself stays.
  void dispose();
}

/// Plays, loops and seeks a scene that [build] makes on a fresh engine at scene time 0. The engine
/// runs on a manual scene clock: moving forward steps it, and seeking back builds again from 0, so
/// every time shows the same poses however it was reached. [clock] is the page's clock for playing.
/// [label] names a node in [Timeline.poses]; by default its `toString()`.
Timeline createTimeline<N>({
  required Clock clock,
  required Writer<N> writer,
  required double ms,
  bool loop = false,
  required void Function(Engine<N> engine) build,
  String Function(N node)? label,
}) {
  if (!ms.isFinite || ms <= 0) {
    throw RangeError('gerak: timeline ms must be finite and above 0, got $ms');
  }
  return _Timeline<N>(clock, writer, ms, loop, build, label ?? _defaultLabel);
}

String _defaultLabel(Object? node) => switch (node) {
  final String text when text.isNotEmpty => text,
  null => 'node',
  _ => node.toString(),
};

final class _Timeline<N> implements Timeline {
  final Clock _clock;
  final Writer<N> _writer;
  @override
  final double ms;
  final bool _loop;
  final void Function(Engine<N> engine) _build;
  final String Function(N node) _label;

  ManualClock? _sceneClock;
  Engine<N>? _engine;
  Set<N> _written = {};
  List<N> _order = [];
  Set<N> _seen = {};
  Map<N, Pose> _lastPoses = {};
  Set<N> _startCuts = {};
  final Set<N> _kept = {};
  bool _showDirty = false;
  double _time = 0;
  bool _playing = false;
  bool _disposed = false;
  bool _scheduled = false;
  double _anchorNow = 0;
  double _anchorScene = 0;
  final Set<void Function(double)> _listeners = {};

  _Timeline(
    this._clock,
    this._writer,
    this.ms,
    this._loop,
    this._build,
    this._label,
  ) {
    _show(0);
  }

  @override
  double get time => _time;

  @override
  bool get playing => _playing;

  void _notify() {
    for (final listener in [..._listeners]) {
      if (_listeners.contains(listener)) listener(_time);
    }
  }

  void _show(double target) {
    final sceneClock = _sceneClock;
    final rebuild = sceneClock == null || target < sceneClock.now();
    final previous = rebuild ? _written : null;
    if (rebuild) {
      _written = {};
      _order = [];
      _seen = {};
      _lastPoses = {};
      _startCuts = {};
    }
    _showDirty = false;
    try {
      if (rebuild) {
        final next = ManualClock();
        _sceneClock = next;
        _engine?.dispose();
        final engine = createEngine(
          clock: next,
          writer: _BuildWriter(this, next, previous),
        );
        _engine = engine;
        _build(engine);
      }
      _sceneClock?.to(target);
    } finally {
      if (previous != null) {
        for (final node in previous) {
          if (!_written.contains(node)) {
            _kept.add(node);
            _showDirty = true;
            _writer.detach(node, keep: true);
          }
        }
      }
      if (_showDirty) {
        _showDirty = false;
        _writer.flush();
      }
      _time = target;
    }
    _notify();
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    _clock.schedule(_onTick);
  }

  void _onTick() {
    _scheduled = false;
    if (_disposed || !_playing) return;
    final raw = _anchorScene + (_clock.now() - _anchorNow);
    if (!_loop && raw >= ms) {
      _playing = false;
      _show(ms);
      return;
    }
    _schedule();
    _show(_loop ? wrap(raw, ms) : raw);
  }

  Map<N, String> _labels() {
    final counts = <String, int>{};
    return {
      for (final node in _order)
        node: () {
          final label = _label(node);
          final count = (counts[label] ?? 0) + 1;
          counts[label] = count;
          return '$label#$count';
        }(),
    };
  }

  @override
  Map<String, Pose> poses() {
    final labels = _labels();
    return {
      for (final MapEntry(key: node, value: pose) in _lastPoses.entries)
        labels[node]!: Map.of(pose),
    };
  }

  @override
  List<String> cuts() {
    final labels = _labels();
    return [
      for (final node in _lastPoses.keys)
        if (_startCuts.contains(node)) labels[node]!,
    ];
  }

  @override
  void play() {
    if (_disposed) throw StateError('gerak: timeline used after dispose');
    if (_playing) return;
    if (!_loop && _time >= ms) _show(0);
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
    final clamped = clamp(target, 0, ms);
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
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _playing = false;
    _engine?.dispose();
    final hadKept = _kept.isNotEmpty;
    for (final node in _kept) {
      _writer.detach(node);
    }
    _kept.clear();
    if (hadKept) _writer.flush();
    _listeners.clear();
  }
}

/// What one build writes through: it notes each node's last pose and passes every call on to the
/// timeline's writer, holding the flush for the end of the show.
final class _BuildWriter<N> extends Writer<N> {
  final _Timeline<N> _timeline;
  final ManualClock _sceneClock;
  final Set<N>? _previous;

  _BuildWriter(this._timeline, this._sceneClock, this._previous);

  @override
  void write(N node, Pose pose) {
    final t = _timeline;
    t._kept.remove(node);
    if (t._seen.add(node)) t._order.add(node);
    t._written.add(node);
    t._lastPoses[node] = Map.of(pose);
    t._showDirty = true;
    t._writer.write(node, pose);
  }

  @override
  void detach(N node, {bool keep = false}) {
    final t = _timeline;
    t._written.remove(node);
    t._lastPoses.remove(node);
    t._startCuts.remove(node);
    _previous?.remove(node);
    t._kept.add(node);
    t._showDirty = true;
    t._writer.detach(node, keep: true);
  }

  @override
  void cut(N node) {
    if (_sceneClock.now() == 0) _timeline._startCuts.add(node);
    _timeline._writer.cut(node);
  }

  @override
  void leaving(N node) => _timeline._writer.leaving(node);

  @override
  void flush() => _timeline._showDirty = true;
}
