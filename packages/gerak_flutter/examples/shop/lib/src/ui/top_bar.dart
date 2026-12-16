import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';
import 'look.dart';

/// The bar over the top of the stage: the sign, the sun or moon button and the cart button.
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
          LookButton(),
          SizedBox(width: 10),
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
    final look = ShopLook.of(context);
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
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  color: look.signInk,
                  letterSpacing: 0.5,
                  height: 1.1,
                  shadows: [Shadow(color: look.signShadow, blurRadius: 6)],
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
          Text(
            'Christmas toys that move',
            style: TextStyle(fontSize: 13, color: look.subtitle),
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

/// A round button in the top bar, drawn by [painter] in the look's ink.
class _RoundButton extends StatelessWidget {
  final CustomPainter painter;

  const _RoundButton({required this.painter});

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    return SizedBox.square(
      dimension: 48,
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
        child: CustomPaint(painter: painter),
      ),
    );
  }
}

/// The button that changes the look: at night it shows the sun, and a tap brings the snowy day; by
/// day it shows the moon, and a tap brings the night. The old look melts off the screen.
class LookButton extends StatelessWidget {
  const LookButton({super.key});

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    return Semantics(
      button: true,
      label: look.night ? 'Switch to day' : 'Switch to night',
      child: GestureDetector(
        key: const ValueKey<String>('look button'),
        behavior: HitTestBehavior.opaque,
        onTap: () => context.read<ShopController>().toggleLook(),
        child: _RoundButton(
          painter: _SunMoonPainter(sun: look.night, ink: look.buttonInk),
        ),
      ),
    );
  }
}

/// A sun with its rays, or a crescent moon, in [ink].
class _SunMoonPainter extends CustomPainter {
  final bool sun;
  final Color ink;

  const _SunMoonPainter({required this.sun, required this.ink});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final fill = Paint()..color = ink;
    if (sun) {
      final ray = Paint()
        ..color = ink
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawCircle(c, 5, fill);
      for (var i = 0; i < 8; i++) {
        final dir = Offset.fromDirection(i * math.pi / 4);
        canvas.drawLine(c + dir * 8, c + dir * 11, ray);
      }
      return;
    }
    final disc = Path()..addOval(Rect.fromCircle(center: c, radius: 9));
    final bite = Path()
      ..addOval(Rect.fromCircle(center: c + const Offset(5, -4), radius: 8));
    canvas.drawPath(Path.combine(PathOperation.difference, disc, bite), fill);
  }

  @override
  bool shouldRepaint(_SunMoonPainter old) => old.sun != sun || old.ink != ink;
}

/// The cart's button: a shopping bag in a round button. The cart opens from it in a later
/// milestone; for now it only shows.
class CartButton extends StatelessWidget {
  const CartButton({super.key});

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final count = context.select<ShopController, int>(
      (shop) => shop.state.cart.count,
    );
    return Semantics(
      label: count == 0
          ? 'Bag, empty'
          : 'Bag, $count ${count == 1 ? 'toy' : 'toys'}',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _RoundButton(painter: _BagPainter(look.buttonInk)),
          if (count > 0)
            Positioned(
              right: -3,
              top: -3,
              child: DecoratedBox(
                key: const ValueKey<String>('bag count'),
                decoration: BoxDecoration(
                  color: look.accent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: look.button, width: 2),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 22,
                    minHeight: 22,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: look.onAccent,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BagPainter extends CustomPainter {
  final Color ink;

  const _BagPainter(this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final c = size.center(Offset.zero);
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c + const Offset(0, 3), width: 18, height: 15),
      const Radius.circular(3),
    );
    canvas.drawRRect(body, stroke);
    final handle = Path()
      ..moveTo(c.dx - 5, c.dy - 4)
      ..lineTo(c.dx - 5, c.dy - 7)
      ..arcToPoint(Offset(c.dx + 5, c.dy - 7), radius: const Radius.circular(5))
      ..lineTo(c.dx + 5, c.dy - 4);
    canvas.drawPath(handle, stroke);
  }

  @override
  bool shouldRepaint(_BagPainter oldDelegate) => oldDelegate.ink != ink;
}
