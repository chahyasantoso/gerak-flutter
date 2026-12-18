import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart';

/// Draws one node at its pose, centred on the canvas origin after the writer's transform.
typedef CanvasDraw<N> = void Function(Canvas canvas, N node, Pose pose);

final class _Entry<N> {
  final N node;
  Pose pose;
  final int order;
  _Entry(this.node, this.pose, this.order);
}

double _finiteOr(double? value, double fallback) =>
    value != null && value.isFinite ? value : fallback;

bool _samePose(Pose a, Pose b) {
  if (a.length != b.length) return false;
  for (final MapEntry(:key, :value) in b.entries) {
    final prev = a[key];
    if (prev == null || prev != value) return false;
  }
  return true;
}

/// A canvas writer: keeps each node's pose and, on a flush after a change, has its [GerakCanvas]
/// paint them in `z` then first-write order, each moved by x and y, turned by `rotate` degrees,
/// scaled and faded, then drawn by [draw].
final class CanvasWriter<N extends Object> extends Writer<N>
    with ChangeNotifier {
  /// Paints one node with its pose on the canvas; called for each node in the order it was first
  /// written.
  final CanvasDraw<N> draw;

  /// When true, skips the offscreen `saveLayer` for semi-transparent nodes and lets [draw] apply
  /// `pose['opacity']` to its own paints directly.
  final bool selfFade;
  final Map<N, _Entry<N>> _entries = {};
  final Map<N, int> _kept = {};
  final Expando<int> _cuts = Expando();
  final Paint _fadePaint = Paint();
  int _nextOrder = 0;
  List<_Entry<N>>? _cachedOrder;
  bool _dirty = false;
  bool _disposed = false;

  @override
  bool get disposed => _disposed;

  CanvasWriter({required this.draw, this.selfFade = false});

  /// How many writes of [node] were cuts.
  int cutsOf(N node) => _cuts[node] ?? 0;

  /// The nodes it holds, in the order they paint.
  List<N> get painted => [for (final entry in _ordered()) entry.node];

  @override
  void write(N node, Pose pose) {
    if (_disposed) throw StateError('gerak: write after dispose');
    final existing = _entries[node];
    if (existing != null) {
      if (_samePose(existing.pose, pose)) return;
      if (_finiteOr(existing.pose['z'], 0) != _finiteOr(pose['z'], 0)) {
        _cachedOrder = null;
      }
      existing.pose = Pose.of(pose);
    } else {
      final order = _kept.remove(node) ?? _nextOrder++;
      _entries[node] = _Entry(node, Pose.of(pose), order);
      _cachedOrder = null;
    }
    _dirty = true;
  }

  @override
  void cut(N node) {
    if (_disposed) return;
    _cuts[node] = cutsOf(node) + 1;
  }

  @override
  void detach(N node, {bool keep = false}) {
    if (_disposed) return;
    final existing = _entries.remove(node);
    if (keep) {
      if (existing != null) _kept[node] = existing.order;
    } else {
      _kept.remove(node);
    }
    if (existing != null) {
      _cachedOrder = null;
      _dirty = true;
    }
  }

  @override
  void flush() {
    if (_disposed || !_dirty) return;
    _dirty = false;
    notifyListeners();
  }

  /// Paints again now, as after the app changed what [draw] draws.
  void redraw() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _entries.clear();
    _kept.clear();
    _cachedOrder = null;
    super.dispose();
  }

  List<_Entry<N>> _ordered() {
    final cached = _cachedOrder;
    if (cached != null) return cached;
    final entries = _entries.values.toList()
      ..sort((a, b) {
        final byZ = _finiteOr(
          a.pose['z'],
          0,
        ).compareTo(_finiteOr(b.pose['z'], 0));
        return byZ != 0 ? byZ : a.order.compareTo(b.order);
      });
    return _cachedOrder = entries;
  }

  /// Paints every node onto [canvas].
  void paint(Canvas canvas) {
    for (final _Entry(:node, :pose) in _ordered()) {
      final opacity = _finiteOr(pose['opacity'], 1).clamp(0, 1).toDouble();
      if (opacity == 0) continue;
      final x = _finiteOr(pose['x'], 0);
      final y = _finiteOr(pose['y'], 0);
      final rotate = _finiteOr(pose['rotate'], 0);
      final scale = _finiteOr(pose['scale'], 1);
      final scaleX = scale * _finiteOr(pose['scaleX'], 1);
      final scaleY = scale * _finiteOr(pose['scaleY'], 1);
      if (!selfFade && opacity < 1) {
        _fadePaint.color = Color.fromRGBO(0, 0, 0, opacity);
        canvas.saveLayer(null, _fadePaint);
      } else {
        canvas.save();
      }
      try {
        if (x != 0 || y != 0) canvas.translate(x, y);
        if (rotate != 0) canvas.rotate(rotate * math.pi / 180);
        if (scaleX != 1 || scaleY != 1) canvas.scale(scaleX, scaleY);
        draw(canvas, node, pose);
      } finally {
        canvas.restore();
      }
    }
  }
}

/// Paints a [CanvasWriter]'s nodes, with the canvas origin at [origin] of its box.
class GerakCanvas<N extends Object> extends StatelessWidget {
  /// The writer whose nodes this canvas paints.
  final CanvasWriter<N> writer;

  /// Where pose `x: 0, y: 0` sits in the canvas: the centre by default.
  final Alignment origin;

  /// The canvas's size when its parent lets it choose, as in [CustomPaint]; under tight
  /// constraints it takes the parent's size.
  final Size size;

  const GerakCanvas({
    super.key,
    required this.writer,
    this.origin = Alignment.topLeft,
    this.size = Size.zero,
  });

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(size: size, painter: _CanvasPainter(writer, origin)),
  );
}

final class _CanvasPainter<N extends Object> extends CustomPainter {
  final CanvasWriter<N> writer;
  final Alignment origin;

  _CanvasPainter(this.writer, this.origin) : super(repaint: writer);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(
      size.width * (origin.x + 1) / 2,
      size.height * (origin.y + 1) / 2,
    );
    writer.paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CanvasPainter<N> old) =>
      !identical(old.writer, writer) || old.origin != origin;
}
