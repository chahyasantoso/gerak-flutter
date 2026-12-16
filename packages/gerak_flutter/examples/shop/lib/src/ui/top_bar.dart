import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';
import 'look.dart';
import 'parts/sack_button.dart';

/// The bar over the top of the stage: the sun or moon button and the gift sack, on the right.
/// The masthead stands under it, behind the 3D shelf (see [Masthead]).
class TopBar extends StatelessWidget {
  const TopBar({super.key});

  /// The bar's height under the status bar.
  static const height = 56.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: const Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 14, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Spacer(), LookButton(), SizedBox(width: 10), SackButton()],
      ),
    ),
  );
}

/// The shop's masthead, drawn on the stage behind the 3D shelf, so the toy at the front stands
/// over its letters as a cover photo stands over a magazine's title. Its letters rise one by one
/// from behind a mask at its baseline, a Santa hat lands on the first, and the strapline sits
/// under a short rule.
class Masthead extends StatelessWidget {
  const Masthead({super.key});

  /// The masthead's type size.
  static const fontSize = 84.0;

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
              // The mask: a letter below the masthead's line is out of sight.
              ClipRect(
                child: SplitText(
                  stage.sign,
                  style: TextStyle(
                    fontFamily: serif,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w700,
                    color: look.signInk,
                    letterSpacing: -3,
                    height: 1.08,
                    shadows: [Shadow(color: look.signShadow, blurRadius: 10)],
                  ),
                ),
              ),
              Positioned(
                left: -10,
                top: 0,
                child: Moved(
                  node: stage.hat,
                  alignment: Alignment.bottomLeft,
                  child: const CustomPaint(
                    size: Size(51, 42),
                    painter: SantaHatPainter(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 1,
                child: ColoredBox(color: look.signInk),
              ),
              const SizedBox(width: 10),
              Text(
                'Christmas toys that move',
                style: TextStyle(
                  fontFamily: serif,
                  fontStyle: FontStyle.italic,
                  fontSize: 17,
                  color: look.signInk,
                  shadows: [Shadow(color: look.signShadow, blurRadius: 4)],
                ),
              ),
            ],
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
    // Drawn on a 34 by 28 grid, scaled to the size it is given.
    canvas.scale(size.width / 34, size.height / 28);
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
