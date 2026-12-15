import 'package:flutter/widgets.dart';

import '../palette.dart';
import 'glow.dart';

/// The lake's water, dusky rose at the shore to near black at the front.
class LakeWater extends StatelessWidget {
  const LakeWater({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: Palette.lake,
        stops: Palette.lakeStops,
      ),
    ),
  );
}

/// The sun's warm glow spreading down the water from the shore, 360 x 220.
class LakeGlow extends StatelessWidget {
  static const size = Size(360, 220);

  const LakeGlow({super.key});

  @override
  Widget build(BuildContext context) => const Glow(
    center: Alignment.topCenter,
    colors: [Color(0x8CFFBE78), Color(0x38DC5A41), Color(0x00DC5A41)],
    stops: [0, 0.45, 0.78],
  );
}

/// A 2 px glint of light, brightest in its middle.
class RippleLine extends StatelessWidget {
  static const double height = 2;

  const RippleLine({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(2)),
      gradient: LinearGradient(
        colors: [Color(0x00FFD696), Color(0xD9FFD696), Color(0x00FFD696)],
      ),
    ),
  );
}

/// A ring on the water, 96 x 30, seen at a slant, with a faint glow.
class WaterRingShape extends StatelessWidget {
  static const size = Size(96, 30);

  const WaterRingShape({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: size, painter: _RingPainter());
}

class _RingPainter extends CustomPainter {
  const _RingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final oval = (Offset.zero & size).deflate(0.75);
    canvas
      ..drawOval(
        oval,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = const Color(0x4DFFC882)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawOval(
        oval,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xC7FFE0A8),
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) => false;
}
