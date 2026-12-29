import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../motion/shop_front.dart' show signText;
import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';
import 'look.dart';
import 'parts/sack_button.dart';

/// The bar at the top right of the stage, under the status bar: the sun or moon button and the
/// gift sack, and no wider than they are. The masthead stands beside it, behind the 3D shelf (see
/// [Masthead]). As a product page opens the look button makes way, and the page's own sack button
/// takes over in the sack's place.
class TopBar extends StatelessWidget {
  const TopBar({super.key});

  /// The bar's height under the status bar.
  static const height = 56.0;

  /// How far below the status bar the buttons' tops stand.
  static const buttonsTop = 8.0;

  /// How far from the right edge of the screen the sack button stands.
  static const buttonsRight = 14.0;

  /// The bar's width, from the right edge of the screen.
  static const buttonsWidth = 48.0 + 10 + 48 + buttonsRight;

  @override
  Widget build(BuildContext context) {
    final product = context.read<ShopStage>().product;
    return SizedBox(
      width: buttonsWidth,
      height: height,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, buttonsTop, buttonsRight, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Moved(
              node: product.topBar,
              selfFade: true,
              child: AsPicture(
                node: product.topBar,
                bleed: 12,
                child: const LookButton(),
              ),
            ),
            const SizedBox(width: 10),
            Moved(node: product.frontSack, child: const SackButton()),
          ],
        ),
      ),
    );
  }
}

/// The shop's masthead, drawn on the stage behind the 3D shelf, so the toy at the front stands
/// over its letters as a cover photo stands over a magazine's title. Its letters rise one by one
/// from behind a mask at its baseline, a Santa hat lands on the first, and the strapline sits
/// under a short rule. The tops of its capitals stand at its own top, level with whatever it is
/// placed beside, and the hat rises above them.
class Masthead extends StatelessWidget {
  /// How wide the title may be: it is set smaller where [fontSize] is wider than that.
  final double titleWidth;

  /// The node whose opacity it fades by: its words as pictures, its hat by its own colours, since
  /// the letter under the hat shows through as they fade.
  final GerakNode node;

  const Masthead({
    super.key,
    required this.node,
    this.titleWidth = double.infinity,
  });

  /// The title's type size where there is room for it.
  static const fontSize = 56.0;

  /// About how tall the masthead stands: its title's line, the rule's gap and the strapline.
  static const height = 80.0;

  /// The type size the title's spacing, its capitals' inset and the hat are given at; they go
  /// with the size it is set in.
  static const _givenAt = 68.0;

  /// How far below the top of its line the title's capitals start, at [_givenAt]: Fraunces'
  /// capitals at the title's line height.
  static const capInset = 9.0;

  static TextStyle _titleStyle(double size, ShopLook look) => TextStyle(
    fontFamily: serif,
    fontSize: size,
    fontWeight: FontWeight.w700,
    color: look.signInk,
    letterSpacing: -2.4 * size / _givenAt,
    height: 1.08,
    shadows: [Shadow(color: look.signShadow, blurRadius: 10)],
  );

  static final Map<double, double> _titleSizeCache = {};

  /// The title's type size: [fontSize], or as much smaller as fits it in [titleWidth]. Its
  /// letter spacing goes with the size, so its width does too.
  double _titleSize(ShopLook look) =>
      _titleSizeCache.putIfAbsent(titleWidth, () {
        if (_titleSizeCache.length >= 16) _titleSizeCache.clear();
        final painter = TextPainter(
          text: TextSpan(text: signText, style: _titleStyle(fontSize, look)),
          textDirection: TextDirection.ltr,
        )..layout();
        final width = painter.width;
        painter.dispose();
        return width <= titleWidth ? fontSize : fontSize * titleWidth / width;
      });

  @override
  Widget build(BuildContext context) {
    final stage = context.read<ShopStage>();
    final look = ShopLook.of(context);
    final size = _titleSize(look);
    final scale = size / _givenAt;
    return IgnorePointer(
      child: Transform.translate(
        offset: Offset(0, -capInset * scale),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                // The mask: a letter below the masthead's line is out of sight.
                AsPicture(
                  node: node,
                  child: ClipRect(
                    child: SplitText(
                      stage.sign,
                      style: _titleStyle(size, look),
                    ),
                  ),
                ),
                Positioned(
                  left: -8 * scale,
                  top: 0,
                  child: Moved(
                    node: stage.hat,
                    alignment: Alignment.bottomLeft,
                    selfFade: true,
                    child: RepaintBoundary(
                      child: _MastheadHat(
                        size: Size(41 * scale, 34 * scale),
                        mastheadNode: node,
                        hatNode: stage.hat,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            AsPicture(
              node: node,
              // Room for the words' shadows (blurRadius: 4).
              bleed: 10,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 24,
                    height: 1,
                    child: ColoredBox(color: look.signInk),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Christmas toys that move',
                    style: TextStyle(
                      fontFamily: serif,
                      fontStyle: FontStyle.italic,
                      fontSize: 15,
                      color: look.signInk,
                      shadows: [Shadow(color: look.signShadow, blurRadius: 4)],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paints the masthead's Santa hat, notifying [SantaHatPainter] only when its effective opacity
/// (`masthead * hat`) changes — never on the hat's idle rotation wobble.
class _MastheadHat extends StatefulWidget {
  final Size size;
  final GerakNode mastheadNode;
  final GerakNode hatNode;

  const _MastheadHat({
    required this.size,
    required this.mastheadNode,
    required this.hatNode,
  });

  @override
  State<_MastheadHat> createState() => _MastheadHatState();
}

class _MastheadHatState extends State<_MastheadHat> {
  late final ValueNotifier<double> _opacity = ValueNotifier(_current());

  double _current() => widget.mastheadNode.opacity * widget.hatNode.opacity;

  void _sync() {
    final next = _current();
    if ((next * 255).round() != (_opacity.value * 255).round()) {
      _opacity.value = next;
    }
  }

  @override
  void initState() {
    super.initState();
    widget.mastheadNode.addListener(_sync);
    widget.hatNode.addListener(_sync);
  }

  @override
  void didUpdateWidget(_MastheadHat old) {
    super.didUpdateWidget(old);
    if (!identical(old.mastheadNode, widget.mastheadNode)) {
      old.mastheadNode.removeListener(_sync);
      widget.mastheadNode.addListener(_sync);
    }
    if (!identical(old.hatNode, widget.hatNode)) {
      old.hatNode.removeListener(_sync);
      widget.hatNode.addListener(_sync);
    }
    _sync();
  }

  @override
  void dispose() {
    widget.mastheadNode.removeListener(_sync);
    widget.hatNode.removeListener(_sync);
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: widget.size,
    painter: SantaHatPainter(opacityListenable: _opacity),
  );
}

/// A Santa hat, its fur band at the bottom left and its pompom drooping to the right.
class SantaHatPainter extends CustomPainter {
  /// How faded it is drawn, when driven directly rather than from [opacityListenable].
  final double opacity;

  /// Optional opacity notifier so fades repaint without widget rebuilds or offscreen layers.
  final ValueListenable<double>? opacityListenable;

  static final Path _cap = Path()
    ..moveTo(5, 22)
    ..cubicTo(6, 10, 16, 2, 28, 7)
    ..lineTo(24, 12)
    ..cubicTo(22, 16, 24, 19, 27, 22)
    ..close();

  static final RRect _band = RRect.fromLTRBR(
    2,
    18,
    30,
    27,
    const Radius.circular(4.5),
  );

  SantaHatPainter({this.opacity = 1, this.opacityListenable})
    : super(repaint: opacityListenable);

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = opacity * (opacityListenable?.value ?? 1.0);
    if (alpha <= 0) return;
    final white = Paint()..color = fadeColour(const Color(0xFFFFFFFF), alpha);
    // Drawn on a 34 by 28 grid, scaled to the size it is given.
    canvas.scale(size.width / 34, size.height / 28);
    canvas
      ..drawPath(
        _cap,
        Paint()..color = fadeColour(const Color(0xFFD62839), alpha),
      )
      ..drawRRect(_band, white)
      ..drawCircle(const Offset(29, 8), 4.5, white);
  }

  @override
  bool shouldRepaint(SantaHatPainter oldDelegate) =>
      oldDelegate.opacity != opacity ||
      !identical(oldDelegate.opacityListenable, opacityListenable);
}

/// A round button in the top bar, drawn by [painter] in the look's ink.
class _RoundButton extends StatelessWidget {
  final CustomPainter painter;

  const _RoundButton({required this.painter});

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final fade = FadeScope.of(context);
    return SizedBox.square(
      dimension: 48,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fadeColour(look.button, fade),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: fadeColour(look.shadow, fade),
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
/// day it shows the moon, and a tap brings the night. The old look melts off the screen, and a tap
/// before it has gone does nothing.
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
        onTap: () {
          if (context.read<ShopStage>().lookMelting.value) return;
          context.read<ShopController>().toggleLook();
        },
        child: _RoundButton(
          painter: _SunMoonPainter(
            sun: look.night,
            ink: fadeColour(look.buttonInk, FadeScope.of(context)),
          ),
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
