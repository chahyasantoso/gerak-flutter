import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../palette.dart';

/// A bicycle wheel, 42 px across, with four spokes and a gold hub.
class Wheel extends StatelessWidget {
  static const double size = 42;

  const Wheel({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size.square(size), painter: _WheelPainter());
}

class _WheelPainter extends CustomPainter {
  const _WheelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const centre = Offset(21, 21);
    final spoke = Paint()
      ..strokeWidth = 1.2
      ..color = const Color(0x8CFFE0B2);
    for (var degrees = 0; degrees < 180; degrees += 45) {
      final radians = degrees * math.pi / 180;
      final d = Offset(math.cos(radians), math.sin(radians)) * 16;
      canvas.drawLine(centre - d, centre + d, spoke);
    }
    canvas
      ..drawCircle(
        centre,
        18,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = Palette.frame,
      )
      ..drawCircle(centre, 3, Paint()..color = Palette.hub);
  }

  @override
  bool shouldRepaint(_WheelPainter old) => false;
}

/// The pedal crank, 20 px across.
class Crank extends StatelessWidget {
  static const double size = 20;

  const Crank({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size.square(size), painter: _CrankPainter());
}

class _CrankPainter extends CustomPainter {
  const _CrankPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawLine(
        const Offset(10, 2),
        const Offset(10, 18),
        Paint()
          ..strokeWidth = 2.4
          ..color = Palette.crank,
      )
      ..drawCircle(const Offset(10, 10), 3, Paint()..color = Palette.frame);
  }

  @override
  bool shouldRepaint(_CrankPainter old) => false;
}

/// The bicycle frame and the pelican riding it, in straw hat, 130 x 105.
class PelicanRider extends StatelessWidget {
  static const size = Size(130, 105);

  const PelicanRider({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: size, painter: _RiderPainter());
}

class _RiderPainter extends CustomPainter {
  const _RiderPainter();

  static Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  static void _oval(
    Canvas canvas,
    Offset centre,
    double rx,
    double ry,
    double degrees,
    Color color,
  ) {
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(degrees * math.pi / 180)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // The frame: chain stay, seat tube, top tube, fork, handlebar and seat post.
    canvas
      ..drawPath(
        Path()
          ..moveTo(35, 77)
          ..lineTo(56, 77)
          ..lineTo(76, 52)
          ..lineTo(50, 52)
          ..close()
          ..moveTo(76, 52)
          ..lineTo(99, 77)
          ..moveTo(76, 52)
          ..lineTo(73, 43)
          ..lineTo(82, 42)
          ..moveTo(50, 52)
          ..lineTo(47, 44),
        _stroke(const Color(0xFFD94B38), 3),
      )
      // The leg to the pedal.
      ..drawLine(
        const Offset(51, 54),
        const Offset(56, 72),
        _stroke(const Color(0xFFF09A3E), 3),
      );
    _oval(canvas, const Offset(52, 42), 16, 12, -18, const Color(0xFFFDF6E9));
    _oval(canvas, const Offset(49, 42), 10, 6, -15, const Color(0xFFE6DBC8));
    const white = Color(0xFFFDF6E9);
    canvas
      // The wing reaching to the handlebar.
      ..drawPath(
        Path()
          ..moveTo(54, 38)
          ..quadraticBezierTo(68, 42, 78, 44),
        _stroke(white, 4.5),
      )
      // The neck.
      ..drawPath(
        Path()
          ..moveTo(61, 36)
          ..quadraticBezierTo(66, 24, 63, 17),
        _stroke(white, 7),
      )
      ..drawCircle(const Offset(63, 16), 6.5, Paint()..color = white)
      // The beak and its pouch.
      ..drawPath(
        Path()
          ..moveTo(68, 15)
          ..lineTo(96, 19)
          ..lineTo(68, 20)
          ..close(),
        Paint()..color = const Color(0xFFF2A93B),
      )
      ..drawPath(
        Path()
          ..moveTo(68, 19)
          ..quadraticBezierTo(81, 30, 94, 19)
          ..close(),
        Paint()..color = const Color(0xFFE37E2B),
      )
      ..drawCircle(const Offset(65, 14.5), 1.3, Paint()..color = Palette.ink);
    // The straw hat.
    final hat = Path()
      ..moveTo(48, 13)
      ..lineTo(63, 3)
      ..lineTo(78, 13)
      ..close();
    canvas
      ..drawPath(hat, Paint()..color = const Color(0xFFD9B36C))
      ..drawPath(
        hat,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFF8A622A),
      );
  }

  @override
  bool shouldRepaint(_RiderPainter old) => false;
}
