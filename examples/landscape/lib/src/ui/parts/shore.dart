import 'package:flutter/widgets.dart';

import '../../domain/scenery.dart';
import '../palette.dart';

/// The dark path along the shore, with a faint warm edge on top.
class Road extends StatelessWidget {
  static const double top = 540, height = 18;

  const Road({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: Color(0x38FFBE8C))),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1B172C), Color(0xFF100F1F)],
      ),
    ),
  );
}

/// A bamboo stalk with five leaves, 70 px wide, in silhouette.
class BambooStalk extends StatelessWidget {
  static const double width = 70;
  final Bamboo bamboo;

  const BambooStalk({super.key, required this.bamboo});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(width, bamboo.height),
    painter: _BambooPainter(bamboo),
  );
}

class _BambooPainter extends CustomPainter {
  final Bamboo bamboo;

  _BambooPainter(this.bamboo);

  @override
  void paint(Canvas canvas, Size size) {
    final h = bamboo.height;
    final lean = bamboo.lean;
    canvas.drawPath(
      Path()
        ..moveTo(35, h)
        ..quadraticBezierTo(35 + lean * 0.5, h * 0.5, 35 + lean, 0),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = bamboo.thickness
        ..color = Palette.shadow,
    );
    final leaves = Path();
    for (final leaf in bamboo.leaves) {
      final (:x, :y, :dir) = leaf;
      leaves
        ..moveTo(x, y)
        ..quadraticBezierTo(x + dir * 18, y - 8, x + dir * 28, y + 4)
        ..quadraticBezierTo(x + dir * 14, y + 6, x, y)
        ..close();
    }
    canvas.drawPath(leaves, Paint()..color = Palette.shadow);
  }

  @override
  bool shouldRepaint(_BambooPainter old) => old.bamboo != bamboo;
}
