import 'package:flutter/widgets.dart';

import '../look.dart';

/// A page's round back button, an arrow pointing left: a 44 px disc in the middle of the 48 px that
/// take a tap.
class PageBackButton extends StatelessWidget {
  final String label;
  final Key? buttonKey;
  final VoidCallback onTap;

  const PageBackButton({
    super.key,
    required this.label,
    required this.onTap,
    this.buttonKey,
  });

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          padding: const EdgeInsets.all(2),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: look.button,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: look.shadow,
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: CustomPaint(painter: _ArrowPainter(look.buttonInk)),
          ),
        ),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  final Color ink;

  const _ArrowPainter(this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawLine(c + const Offset(-7, 0), c + const Offset(7, 0), stroke)
      ..drawPath(
        Path()
          ..moveTo(c.dx - 1, c.dy - 6)
          ..lineTo(c.dx - 7, c.dy)
          ..lineTo(c.dx - 1, c.dy + 6),
        stroke,
      );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.ink != ink;
}
