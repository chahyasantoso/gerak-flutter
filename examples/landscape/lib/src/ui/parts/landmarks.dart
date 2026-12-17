import 'package:flutter/widgets.dart';

import '../palette.dart';

/// The pagoda on the far right and the torii gate by the shore, over the whole 1280 x 720 scene.
class Landmarks extends StatelessWidget {
  static const size = Size(1280, 720);

  const Landmarks({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: size, painter: _LandmarksPainter());
}

class _LandmarksPainter extends CustomPainter {
  const _LandmarksPainter();

  @override
  void paint(Canvas canvas, Size size) {
    _pagoda(canvas);
    _torii(canvas);
  }

  void _pagoda(Canvas canvas) {
    final paint = Paint()..color = Palette.ink;
    canvas
      ..save()
      ..translate(1040, 312)
      ..drawRect(const Rect.fromLTWH(37, 0, 4, 34), paint)
      ..drawCircle(const Offset(39, 6), 3, paint);
    for (var storey = 0; storey < 5; storey++) {
      final y = 32.0 + storey * 28;
      final w = 44.0 + storey * 8;
      final x = 39 - w * 0.5;
      canvas
        ..drawPath(
          Path()
            ..moveTo(x - 10, y + 10)
            ..quadraticBezierTo(x + w * 0.25, y + 6, x + w * 0.5, y)
            ..quadraticBezierTo(x + w * 0.75, y + 6, x + w + 10, y + 10)
            ..lineTo(x + w + 2, y + 16)
            ..lineTo(x - 2, y + 16)
            ..close(),
          paint,
        )
        ..drawRect(Rect.fromLTWH(x + 6, y + 16, w - 12, 14), paint);
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(-30, 180)
          ..quadraticBezierTo(40, 164, 115, 178)
          ..lineTo(130, 228)
          ..lineTo(-40, 228)
          ..close(),
        paint,
      )
      ..restore();
  }

  void _torii(Canvas canvas) {
    final red = Paint()..color = Palette.torii;
    canvas
      ..save()
      ..translate(230, 468)
      ..drawPath(
        Path()
          ..moveTo(0, 6)
          ..quadraticBezierTo(48, 13, 96, 6)
          ..lineTo(92, 14)
          ..quadraticBezierTo(48, 19, 4, 14)
          ..close(),
        Paint()..color = const Color(0xFF281524),
      )
      ..drawPath(
        Path()
          ..moveTo(4, 12)
          ..quadraticBezierTo(48, 18, 92, 12)
          ..lineTo(90, 19)
          ..quadraticBezierTo(48, 24, 6, 19)
          ..close(),
        red,
      )
      ..drawRect(const Rect.fromLTWH(10, 27, 76, 6), red)
      ..drawRect(const Rect.fromLTWH(20, 18, 8, 58), red)
      ..drawRect(const Rect.fromLTWH(68, 18, 8, 58), red)
      ..drawRect(
        const Rect.fromLTWH(45, 18, 6, 11),
        Paint()..color = const Color(0xFF1A1426),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_LandmarksPainter old) => false;
}

/// The torii's red reflection on the lake, 140 x 80.
class ToriiReflection extends StatelessWidget {
  static const size = Size(140, 80);

  const ToriiReflection({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: size, painter: _ReflectionPainter());
}

class _ReflectionPainter extends CustomPainter {
  const _ReflectionPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x59B43434);
    canvas.drawPath(
      Path()
        ..addRect(const Rect.fromLTWH(42, 0, 8, 54))
        ..addRect(const Rect.fromLTWH(90, 0, 8, 54))
        ..addRect(const Rect.fromLTWH(32, 40, 76, 6)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_ReflectionPainter old) => false;
}
