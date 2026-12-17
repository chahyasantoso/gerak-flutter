import 'package:flutter/widgets.dart';

/// A bird in silhouette, 28 x 14, wings up.
class BirdShape extends StatelessWidget {
  static const size = Size(28, 14);

  const BirdShape({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: size, painter: _BirdPainter());
}

class _BirdPainter extends CustomPainter {
  const _BirdPainter();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(1, 11)
      ..quadraticBezierTo(8, 2, 14, 9)
      ..quadraticBezierTo(20, 2, 27, 11),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1D1834),
  );

  @override
  bool shouldRepaint(_BirdPainter old) => false;
}

/// A sakura petal, 12 x 10, pink or pale.
class PetalShape extends StatelessWidget {
  static const size = Size(12, 10);
  final bool light;

  const PetalShape({super.key, required this.light});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: size, painter: _PetalPainter(light));
}

class _PetalPainter extends CustomPainter {
  final bool light;

  _PetalPainter(this.light);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(6, 1)
      ..cubicTo(10, 1, 11, 6, 6, 9)
      ..cubicTo(1, 6, 2, 1, 6, 1)
      ..close(),
    Paint()..color = light ? const Color(0xBFFFE0E8) : const Color(0xD9FFC6D4),
  );

  @override
  bool shouldRepaint(_PetalPainter old) => old.light != light;
}

/// A red paper lantern on its string, 40 x 84, hanging from the top.
class LanternShape extends StatelessWidget {
  static const size = Size(40, 84);

  const LanternShape({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: size, painter: _LanternPainter());
}

class _LanternPainter extends CustomPainter {
  const _LanternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const dark = Color(0xFF181426);
    canvas
      ..drawLine(
        const Offset(20, 0),
        const Offset(20, 24),
        Paint()
          ..strokeWidth = 1.6
          ..color = dark,
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(20, 44), width: 28, height: 40),
        Paint()..color = const Color(0xFFD93A2B),
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(20, 44), width: 18, height: 30),
        Paint()..color = const Color(0x73FFC86E),
      )
      ..drawRRect(
        RRect.fromLTRBR(13, 22, 27, 26, const Radius.circular(1)),
        Paint()..color = dark,
      )
      ..drawRRect(
        RRect.fromLTRBR(13, 62, 27, 66, const Radius.circular(1)),
        Paint()..color = dark,
      )
      ..drawLine(
        const Offset(20, 66),
        const Offset(20, 80),
        Paint()
          ..strokeWidth = 2
          ..color = const Color(0xFFD9A34A),
      );
  }

  @override
  bool shouldRepaint(_LanternPainter old) => false;
}
