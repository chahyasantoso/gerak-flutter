import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../motion/shop_stage.dart';
import 'palette.dart';

/// The bar over the top of the stage: the sign and the cart button.
class TopBar extends StatelessWidget {
  const TopBar({super.key});

  /// The bar's height under the status bar.
  static const height = 72.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: const Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 14, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Sign()),
          CartButton(),
        ],
      ),
    ),
  );
}

/// The shop's sign: its letters drop in one by one and swing like hanging ornaments, and a
/// Santa hat lands on the first.
class Sign extends StatelessWidget {
  const Sign({super.key});

  @override
  Widget build(BuildContext context) {
    final stage = context.read<ShopStage>();
    return IgnorePointer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              SplitText(
                stage.sign,
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  color: Palette.signInk,
                  letterSpacing: 0.5,
                  height: 1.1,
                  shadows: [Shadow(color: Color(0x66000000), blurRadius: 6)],
                ),
                // Each letter hangs from its top, as an ornament does.
                pieceAlignment: Alignment.topCenter,
              ),
              Positioned(
                left: -9,
                top: -15,
                child: Moved(
                  node: stage.hat,
                  alignment: Alignment.bottomLeft,
                  child: const CustomPaint(
                    size: Size(34, 28),
                    painter: SantaHatPainter(),
                  ),
                ),
              ),
            ],
          ),
          const Text(
            'Christmas toys that move',
            style: TextStyle(fontSize: 13, color: Palette.gold),
          ),
        ],
      ),
    );
  }
}

/// A Santa hat, its fur band at the bottom left and its pompom drooping to the right.
class SantaHatPainter extends CustomPainter {
  const SantaHatPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final white = Paint()..color = const Color(0xFFFFFFFF);
    canvas
      ..drawPath(
        Path()
          ..moveTo(5, 22)
          ..cubicTo(6, 10, 16, 2, 28, 7)
          ..lineTo(24, 12)
          ..cubicTo(22, 16, 24, 19, 27, 22)
          ..close(),
        Paint()..color = const Color(0xFFD62839),
      )
      ..drawRRect(
        RRect.fromLTRBR(2, 18, 30, 27, const Radius.circular(4.5)),
        white,
      )
      ..drawCircle(const Offset(29, 8), 4.5, white);
  }

  @override
  bool shouldRepaint(SantaHatPainter oldDelegate) => false;
}

/// The cart's button: a shopping bag in a round white button. The cart opens from it in a later
/// milestone; for now it only shows.
class CartButton extends StatelessWidget {
  const CartButton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Cart, empty',
    child: const SizedBox.square(
      dimension: 48,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.card,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0x1F000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: CustomPaint(painter: _BagPainter()),
      ),
    ),
  );
}

class _BagPainter extends CustomPainter {
  const _BagPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final c = size.center(Offset.zero);
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c + const Offset(0, 3), width: 18, height: 15),
      const Radius.circular(3),
    );
    canvas.drawRRect(body, ink);
    final handle = Path()
      ..moveTo(c.dx - 5, c.dy - 4)
      ..lineTo(c.dx - 5, c.dy - 7)
      ..arcToPoint(Offset(c.dx + 5, c.dy - 7), radius: const Radius.circular(5))
      ..lineTo(c.dx + 5, c.dy - 4);
    canvas.drawPath(handle, ink);
  }

  @override
  bool shouldRepaint(_BagPainter oldDelegate) => false;
}
