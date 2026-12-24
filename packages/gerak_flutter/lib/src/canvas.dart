import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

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

double _opacityOf(Pose pose) =>
    _finiteOr(pose['opacity'], 1).clamp(0, 1).toDouble();

bool _samePose(Pose a, Pose b) {
  if (a.length != b.length) return false;
  for (final key in b.keys) {
    final prev = a[key];
    if (prev == null || prev != b[key]) return false;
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
    for (final entry in _ordered()) {
      _paintOne(canvas, entry);
    }
  }

  void _paintOne(Canvas canvas, _Entry<N> entry) {
    final _Entry(:node, :pose) = entry;
    final opacity = _opacityOf(pose);
    if (opacity == 0) return;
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

/// A canvas writer for many nodes that are each a picture from one image, such as a game's coins,
/// sparks or crowd: it hands them to the canvas together, in one call, where a [CanvasWriter] makes
/// several for each node. Show it with a [GerakCanvas].
///
/// ```dart
/// final coins = SpriteWriter<Coin>(
///   image: sheet,
///   sprite: (coin, pose) => Rect.fromLTWH(32.0 * coin.kind, 0, 32, 32),
/// );
/// ```
///
/// Each node is moved, turned, scaled and faded by its pose as in a [CanvasWriter], about the
/// centre of its sprite, and painted in the same order. A node stretched by `scaleX` or `scaleY`
/// is drawn in a call of its own, as a batch can't stretch: use `scale` for the many.
final class SpriteWriter<N extends Object> extends CanvasWriter<N> {
  /// The image every sprite is a part of. It is the caller's to dispose.
  final ui.Image image;

  /// The part of [image], in its pixels, that shows a node at its pose. A sprite that changes over
  /// time, such as a walk, can read a key of its own from the pose.
  final Rect Function(N node, Pose pose) sprite;

  /// How many pixels of [image] make one of the canvas: 3 for an image drawn for a 3x screen.
  final double imageScale;

  /// How the image is smoothed where it is scaled: [FilterQuality.none] for pixel art.
  final FilterQuality filterQuality;

  final Paint _paint;
  Float32List _transforms = Float32List(0);
  Float32List _rects = Float32List(0);
  Int32List _colours = Int32List(0);

  SpriteWriter({
    required this.image,
    required this.sprite,
    this.imageScale = 1,
    this.filterQuality = FilterQuality.low,
  }) : assert(imageScale > 0 && imageScale < double.infinity),
       _paint = Paint()..filterQuality = filterQuality,
       super(
         selfFade: true,
         draw: (canvas, node, pose) {
           final from = sprite(node, pose);
           canvas.drawImageRect(
             image,
             from,
             Rect.fromCenter(
               center: Offset.zero,
               width: from.width / imageScale,
               height: from.height / imageScale,
             ),
             Paint()
               ..filterQuality = filterQuality
               ..color = Color.fromRGBO(0, 0, 0, _opacityOf(pose)),
           );
         },
       );

  @override
  void paint(Canvas canvas) {
    final entries = _ordered();
    if (_colours.length < entries.length) {
      // Room to grow, so a crowd coming in one by one doesn't make new lists each frame.
      final room = math.max(16, entries.length * 2);
      _transforms = Float32List(room * 4);
      _rects = Float32List(room * 4);
      _colours = Int32List(room);
    }
    var count = 0;
    var faded = false;
    void drawBatch() {
      if (count == 0) return;
      canvas.drawRawAtlas(
        image,
        Float32List.sublistView(_transforms, 0, count * 4),
        Float32List.sublistView(_rects, 0, count * 4),
        faded ? Int32List.sublistView(_colours, 0, count) : null,
        faded ? BlendMode.modulate : null,
        null,
        _paint,
      );
      count = 0;
      faded = false;
    }

    for (final entry in entries) {
      final pose = entry.pose;
      final opacity = _opacityOf(pose);
      if (opacity == 0) continue;
      if (_finiteOr(pose['scaleX'], 1) != _finiteOr(pose['scaleY'], 1)) {
        drawBatch();
        _paintOne(canvas, entry);
        continue;
      }
      final from = sprite(entry.node, pose);
      final scale =
          _finiteOr(pose['scale'], 1) *
          _finiteOr(pose['scaleX'], 1) /
          imageScale;
      final turn = _finiteOr(pose['rotate'], 0) * math.pi / 180;
      final cos = turn == 0 ? scale : math.cos(turn) * scale;
      final sin = turn == 0 ? 0.0 : math.sin(turn) * scale;
      final midX = from.width / 2, midY = from.height / 2;
      final i = count * 4;
      _transforms[i] = cos;
      _transforms[i + 1] = sin;
      _transforms[i + 2] = _finiteOr(pose['x'], 0) - cos * midX + sin * midY;
      _transforms[i + 3] = _finiteOr(pose['y'], 0) - sin * midX - cos * midY;
      _rects[i] = from.left;
      _rects[i + 1] = from.top;
      _rects[i + 2] = from.right;
      _rects[i + 3] = from.bottom;
      _colours[count] = ((opacity * 255).round() << 24) | 0xFFFFFF;
      if (opacity < 1) faded = true;
      count += 1;
    }
    drawBatch();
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
