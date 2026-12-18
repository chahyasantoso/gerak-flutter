import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:gerak/moves.dart' show KickParams, kick;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../motion/sack_stage.dart';
import '../../motion/shop_stage.dart';
import '../../state/shop_controller.dart';
import '../look.dart';
import 'rolling_price.dart';

/// Santa's gift sack: red, gathered at its neck with a gold drawstring tied in a bow. [fill] is
/// how full it is: 1 plump and round, 0 empty, slumped, its mouth flopped over.
class SackPainter extends CustomPainter {
  final double fill;

  /// How faded it is drawn, for a [FadeScope].
  final double opacity;

  const SackPainter({this.fill = 1, this.opacity = 1});

  static const _red = Color(0xFFD13A3F);
  static const _shade = Color(0xFF9C2430);
  static const _gold = Color(0xFFE8B84A);
  static const _goldDark = Color(0xFFB98A23);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final f = fill.clamp(0.0, 1.0);
    double l(double limp, double full) => lerpDouble(limp, full, f)!;
    Offset p(double x, double y) => Offset(x * w, y * h);

    // The neck, where the drawstring gathers it, and how far its mouth flops over when empty.
    final neckY = l(0.5, 0.32);
    final neckHalf = l(0.12, 0.12);
    final flop = l(0.2, 0);
    final body = Path()
      ..moveTo(p(0.5 + neckHalf, neckY).dx, p(0, neckY).dy)
      ..cubicTo(
        p(l(0.8, 0.9), l(0.58, 0.42)).dx,
        p(0, l(0.58, 0.42)).dy,
        p(l(0.94, 0.97), l(0.86, 0.8)).dx,
        p(0, l(0.86, 0.8)).dy,
        p(l(0.86, 0.8), 0.95).dx,
        p(0, 0.95).dy,
      )
      ..quadraticBezierTo(
        p(0.5, l(0.99, 1.0)).dx,
        p(0, l(0.99, 1.0)).dy,
        p(l(0.14, 0.2), 0.95).dx,
        p(0, 0.95).dy,
      )
      ..cubicTo(
        p(l(0.06, 0.03), l(0.86, 0.8)).dx,
        p(0, l(0.86, 0.8)).dy,
        p(l(0.2, 0.1), l(0.58, 0.42)).dx,
        p(0, l(0.58, 0.42)).dy,
        p(0.5 - neckHalf, neckY).dx,
        p(0, neckY).dy,
      )
      ..close();
    Color c(Color colour) => fadeColour(colour, opacity);
    canvas.drawPath(body, Paint()..color = c(_red));
    // A shade down its left side, and a shine on its right.
    canvas
      ..save()
      ..clipPath(body)
      ..drawOval(
        Rect.fromLTWH(-0.3 * w, 0.2 * h, 0.62 * w, 0.95 * h),
        Paint()..color = c(_shade.withValues(alpha: 0.55)),
      )
      ..drawOval(
        Rect.fromCenter(
          center: p(0.66, l(0.74, 0.56)),
          width: 0.14 * w,
          height: 0.2 * h,
        ),
        Paint()..color = c(const Color(0x40FFFFFF)),
      )
      ..restore();

    // The mouth above the neck: a gathered ruffle, flopped to the right when the sack is empty.
    final mouth = Path()
      ..moveTo(p(0.5 - neckHalf, neckY).dx, p(0, neckY).dy)
      ..quadraticBezierTo(
        p(0.32 + flop, neckY - l(0.1, 0.2)).dx,
        p(0, neckY - l(0.1, 0.2)).dy,
        p(0.36 + flop * 1.6, neckY - l(0.08, 0.24)).dx,
        p(0, neckY - l(0.08, 0.24)).dy,
      )
      ..quadraticBezierTo(
        p(0.5 + flop * 1.4, neckY - l(0.04, 0.17)).dx,
        p(0, neckY - l(0.04, 0.17)).dy,
        p(0.64 + flop * 1.6, neckY - l(0.0, 0.24)).dx,
        p(0, neckY - l(0.0, 0.24)).dy,
      )
      ..quadraticBezierTo(
        p(0.68 + flop, neckY - l(0.02, 0.2)).dx,
        p(0, neckY - l(0.02, 0.2)).dy,
        p(0.5 + neckHalf, neckY).dx,
        p(0, neckY).dy,
      )
      ..close();
    canvas.drawPath(mouth, Paint()..color = c(_shade));

    // The drawstring round the neck, and its bow with two loops and two tails.
    final cord = Paint()
      ..color = c(_gold)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.07 * w
      ..strokeCap = StrokeCap.round;
    final knot = p(0.5, neckY + 0.02);
    canvas.drawLine(
      p(0.5 - neckHalf - 0.03, neckY + 0.02),
      p(0.5 + neckHalf + 0.03, neckY + 0.02),
      cord,
    );
    final loop = Paint()
      ..color = c(_gold)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.055 * w
      ..strokeJoin = StrokeJoin.round;
    for (final side in const [-1.0, 1.0]) {
      canvas
        ..drawPath(
          Path()
            ..moveTo(knot.dx, knot.dy)
            ..cubicTo(
              knot.dx + side * 0.2 * w,
              knot.dy - 0.16 * h,
              knot.dx + side * 0.24 * w,
              knot.dy + 0.06 * h,
              knot.dx,
              knot.dy,
            ),
          loop,
        )
        ..drawLine(
          knot,
          knot + Offset(side * 0.08 * w, 0.17 * h),
          cord..strokeWidth = 0.05 * w,
        );
    }
    canvas.drawCircle(knot, 0.05 * w, Paint()..color = c(_goldDark));
  }

  @override
  bool shouldRepaint(SackPainter old) =>
      old.fill != fill || old.opacity != opacity;
}

/// A sack, drawn as full as [full] says, easing between full and empty.
class Sack extends StatelessWidget {
  final bool full;
  final double size;

  const Sack({super.key, required this.full, required this.size});

  @override
  Widget build(BuildContext context) {
    final reduced = context.read<ShopStage>().reduced;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: full ? 1 : 0),
      duration: Duration(milliseconds: reduced ? 0 : 520),
      curve: Curves.elasticOut,
      builder: (context, fill, _) => CustomPaint(
        size: Size.square(size),
        painter: SackPainter(fill: fill),
      ),
    );
  }
}

/// The gift sack's button: a round button with the sack in it, and how many toys are in it on a
/// red badge that rolls to a new count. It bumps when something drops in. A tap opens the sack's
/// page, which grows out of it. The product page's is the one presents fly into ([landing]).
class SackButton extends StatefulWidget {
  final bool landing;

  /// The button's key, for tests: `sack button` unless given.
  final Key buttonKey;

  const SackButton({
    super.key,
    this.landing = false,
    this.buttonKey = const ValueKey<String>('sack button'),
  });

  @override
  State<SackButton> createState() => _SackButtonState();
}

class _SackButtonState extends State<SackButton> with GerakOwner<SackButton> {
  late final ShopStage _stage;
  late final GerakElement<Object> _element;
  GerakNode get _node => _element.gerakNode;

  // The badge's count, which fades in anew when it changes with reduced motion.
  late final GerakElement<Object> _badgeElement;
  GerakNode get _badge => _badgeElement.gerakNode;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>();
    _element = own(_stage.engine, const {}, name: 'sack button')
      ..lane('bump', mode: LaneMode.add);
    _badgeElement = own(_stage.engine, const {}, name: 'sack count');
    _stage.sack.bumps.addListener(_bump);
    _stage.sack.shown.addListener(_counted);
    if (widget.landing) _stage.sack.landing = _node;
  }

  @override
  void dispose() {
    _stage.sack.bumps.removeListener(_bump);
    _stage.sack.shown.removeListener(_counted);
    if (identical(_stage.sack.landing, _node)) _stage.sack.landing = null;
    super.dispose();
  }

  /// Something dropped in: the sack swells and wobbles, and settles.
  void _bump() => _element.run(
    kick,
    const KickParams(
      speed: {'scale': 7, 'rotate': -260},
      stiffness: 420,
      damping: 13,
    ),
    lane: 'bump',
  );

  /// With reduced motion the count does not roll: the new one fades in.
  void _counted() {
    if (!_stage.reduced) return;
    _badgeElement
      ..cut()
      ..run(_fadeIn, 200.0);
  }

  void _open() {
    if (_stage.activeSack?.busy ?? false) return;
    _stage.sack.from = place(_node);
    context.read<ShopController>().openSack();
  }

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final fade = FadeScope.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: _stage.sack.shown,
      builder: (context, count, _) => Semantics(
        button: true,
        label: count == 0
            ? 'Sack, empty'
            : 'Sack, $count ${count == 1 ? 'toy' : 'toys'}',
        excludeSemantics: true,
        child: GestureDetector(
          key: widget.buttonKey,
          behavior: HitTestBehavior.opaque,
          onTap: _open,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Moved(
                node: _node,
                child: SizedBox.square(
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
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: CustomPaint(
                          size: const Size.square(sackButtonSize),
                          painter: SackPainter(opacity: fade),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (count > 0)
                Positioned(
                  right: -4,
                  top: -4,
                  child: _Badge(count: count, look: look, node: _badge),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fades in from nothing over `ms`.
final _fadeIn = Move<double>((t, _, ms, _) {
  if (t >= ms + 1) return null;
  return {'opacity': (t / ms).clamp(0.0, 1.0)};
}, name: 'fade in');

/// The count on the sack, a red badge: its digits roll to a new count; with reduced motion the new
/// count fades in ([node]).
class _Badge extends StatelessWidget {
  final int count;
  final ShopLook look;
  final GerakNode node;

  const _Badge({required this.count, required this.look, required this.node});

  @override
  Widget build(BuildContext context) {
    final fade = FadeScope.of(context);
    final style = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w800,
      color: fadeColour(look.onAccent, fade),
      height: 1,
    );
    return DecoratedBox(
      key: const ValueKey<String>('sack count'),
      decoration: BoxDecoration(
        color: fadeColour(look.accent, fade),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: fadeColour(look.button, fade), width: 2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Center(
            widthFactor: 1,
            child: Moved(
              node: node,
              child: RollingPrice('$count', style: style),
            ),
          ),
        ),
      ),
    );
  }
}
