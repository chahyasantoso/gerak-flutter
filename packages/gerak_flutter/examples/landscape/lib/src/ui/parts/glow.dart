import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A soft radial glow like CSS's `radial-gradient(ellipse at …)` with its default size, the
/// farthest corner: the gradient's 100% stop lies on an ellipse through the box's corners, √2 times
/// the half-size. [oval] clips it to the box's ellipse, like `border-radius: 50%`.
class Glow extends StatelessWidget {
  final List<Color> colors;
  final List<double> stops;
  final Alignment center;
  final bool oval;

  const Glow({
    super.key,
    required this.colors,
    required this.stops,
    this.center = Alignment.center,
    this.oval = false,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _GlowPainter(colors, stops, center, oval),
    size: Size.infinite,
  );
}

class _GlowPainter extends CustomPainter {
  final List<Color> colors;
  final List<double> stops;
  final Alignment center;
  final bool oval;

  _GlowPainter(this.colors, this.stops, this.center, this.oval);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (rect.isEmpty) return;
    canvas.save();
    if (oval) canvas.clipPath(Path()..addOval(rect));
    final c = center.withinRect(rect);
    // The farthest corner, in each axis on its own, stretched by √2 as CSS does for an ellipse.
    final rx = math.max(c.dx, size.width - c.dx) * math.sqrt2;
    final ry = math.max(c.dy, size.height - c.dy) * math.sqrt2;
    // Paints a circle of radius rx, squashed to ry, so the gradient follows the ellipse.
    canvas
      ..translate(c.dx, c.dy)
      ..scale(1, ry / rx);
    final shader = RadialGradient(
      colors: colors,
      stops: stops,
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: rx));
    canvas.drawRect(
      Rect.fromLTRB(
        -c.dx,
        -c.dy * rx / ry,
        size.width - c.dx,
        (size.height - c.dy) * rx / ry,
      ),
      Paint()..shader = shader,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.center != center || old.oval != oval || old.colors != colors;
}
