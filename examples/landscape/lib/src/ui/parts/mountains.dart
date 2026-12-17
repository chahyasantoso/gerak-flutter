import 'package:flutter/widgets.dart';

import '../../domain/scenery.dart';
import 'glow.dart';

/// One mountain ridge across 1440 x 720, filled with its gradient down to the shore line at 540.
class RidgeShape extends StatelessWidget {
  static const size = Size(1440, 720);
  final Ridge ridge;

  const RidgeShape({super.key, required this.ridge});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: size, painter: _RidgePainter(ridge));
}

class _RidgePainter extends CustomPainter {
  final Ridge ridge;

  _RidgePainter(this.ridge);

  @override
  void paint(Canvas canvas, Size size) {
    final heights = ridge.heights;
    final step = size.width / (heights.length - 1);
    const bottom = 540.0;
    final path = Path()
      ..moveTo(0, bottom)
      ..lineTo(0, heights.first);
    for (var i = 1; i < heights.length; i++) {
      path.lineTo(i * step, heights[i]);
    }
    path
      ..lineTo(size.width, bottom)
      ..close();
    // An SVG gradient spans the shape's own box, top of the peaks to the shore.
    final bounds = path.getBounds();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(ridge.top), Color(ridge.bottom)],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_RidgePainter old) => old.ridge != ridge;
}

/// A soft band of warm mist, 1520 x 90.
class MistBand extends StatelessWidget {
  static const size = Size(1520, 90);

  const MistBand({super.key});

  @override
  Widget build(BuildContext context) => const Glow(
    oval: true,
    colors: [Color(0x40FFCEAA), Color(0x00FFBEA0)],
    stops: [0, 0.7],
  );
}
