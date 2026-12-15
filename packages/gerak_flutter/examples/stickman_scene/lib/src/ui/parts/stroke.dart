import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

/// A path drawn in frame px, as far along as its node's `draw` share says: 0 shows nothing, 1 the
/// whole path. The node's opacity fades it as usual.
class Stroke extends StatelessWidget {
  final GerakNode node;
  final MotionPath path;
  final Color color;
  final double width;

  const Stroke({
    super.key,
    required this.node,
    required this.path,
    required this.color,
    required this.width,
  });

  @override
  Widget build(BuildContext context) => Moved(
    node: node,
    builder: (context, pose, _) => CustomPaint(
      painter: _StrokePainter(
        metric: _metricOf(path),
        draw: (pose['draw'] ?? 0).toDouble(),
        color: color,
        width: width,
      ),
    ),
  );
}

final _metrics = Expando<ui.PathMetric>();

/// [path] as one Flutter path metric, built once per path.
ui.PathMetric _metricOf(MotionPath path) => _metrics[path] ??= () {
  final line = Path();
  for (final (index, c) in path.segments.indexed) {
    if (index == 0) line.moveTo(c.x0, c.y0);
    line.cubicTo(c.x1, c.y1, c.x2, c.y2, c.x3, c.y3);
  }
  return line.computeMetrics().first;
}();

class _StrokePainter extends CustomPainter {
  final ui.PathMetric metric;
  final double draw;
  final Color color;
  final double width;

  const _StrokePainter({
    required this.metric,
    required this.draw,
    required this.color,
    required this.width,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (draw <= 0) return;
    canvas.drawPath(
      metric.extractPath(0, metric.length * draw.clamp(0, 1)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_StrokePainter old) =>
      old.draw != draw ||
      old.metric != metric ||
      old.color != color ||
      old.width != width;
}
