import 'package:flutter/widgets.dart';

import '../palette.dart';

/// The frame's still background: two soft glows on the dark base and a faint grid.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key});

  @override
  Widget build(BuildContext context) => const Stack(
    fit: StackFit.expand,
    children: [
      DecoratedBox(decoration: BoxDecoration(color: Palette.frame)),
      // Radii are in shortest sides, matched to the web's farthest-corner circles on 960 x 540.
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.16),
            radius: 1.06,
            colors: [Color(0x29E8A33D), Color(0x00E8A33D)],
            stops: [0, 0.58],
          ),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.6, 0.6),
            radius: 1.63,
            colors: [Color(0x1F4DABF7), Color(0x004DABF7)],
            stops: [0, 0.5],
          ),
        ),
      ),
      CustomPaint(painter: _GridPainter()),
    ],
  );
}

class _GridPainter extends CustomPainter {
  const _GridPainter();

  static const _cell = 48.0;
  static const _inset = 40.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x08FFFFFF)
      ..strokeWidth = 1;
    for (var x = -_inset; x <= size.width + _inset; x += _cell) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = -_inset; y <= size.height + _inset; y += _cell) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}
