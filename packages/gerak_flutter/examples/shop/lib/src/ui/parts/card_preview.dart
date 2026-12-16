import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../domain/checkout.dart';

/// How wide the card is drawn at most, and its height for its width.
const cardWidth = 280.0;
const cardAspect = 1.586;

/// The payment card as it is typed in: its front shows the number, the name and the expiry, its
/// back the CVV. The two faces are [Moved] by [front] and [back], which turn it over: a
/// [DepthStack] draws the face towards the eye over the other, through one [Perspective].
class CardPreview extends StatelessWidget {
  final GerakNode front;
  final GerakNode back;
  final String number;
  final String name;
  final String expiry;
  final String cvv;

  const CardPreview({
    super.key,
    required this.front,
    required this.back,
    required this.number,
    required this.name,
    required this.expiry,
    required this.cvv,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = math.min(box.maxWidth, cardWidth);
      final size = Size(width, width / cardAspect);
      final digits = digitsOf(number);
      final shown = cardGroups((digits + '•' * 16).substring(0, 16));
      return Semantics(
        label:
            'Card, ending ${digits.length >= 4 ? digits.substring(digits.length - 4) : 'blank'}',
        excludeSemantics: true,
        child: SizedBox.fromSize(
          size: size,
          child: Perspective(
            distance: 900,
            child: DepthStack(
              children: [
                Moved(
                  key: const ValueKey<String>('card back'),
                  node: back,
                  child: _Face(
                    size: size,
                    child: _Back(cvv: cvv, size: size),
                  ),
                ),
                Moved(
                  key: const ValueKey<String>('card front'),
                  node: front,
                  child: _Face(
                    size: size,
                    child: _Front(
                      number: shown,
                      name: name.trim().isEmpty
                          ? 'YOUR NAME'
                          : name.toUpperCase(),
                      expiry: expiry.isEmpty ? 'MM/YY' : expiry,
                      size: size,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// A face of the card: its rounded box, deep red with a sheen.
class _Face extends StatelessWidget {
  final Size size;
  final Widget child;

  const _Face({required this.size, required this.child});

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
    size: size,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size.width * 0.055),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD8404B), Color(0xFF8E1823), Color(0xFF5E0F1A)],
          stops: [0, 0.65, 1],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size.width * 0.055),
        child: child,
      ),
    ),
  );
}

const _cardInk = Color(0xFFFFF4E0);
const _cardDim = Color(0xB3FFF4E0);
const _gold = Color(0xFFE8B84A);

class _Front extends StatelessWidget {
  final String number;
  final String name;
  final String expiry;
  final Size size;

  const _Front({
    required this.number,
    required this.name,
    required this.expiry,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final u = size.width / cardWidth;
    TextStyle style(
      double size, {
      FontWeight weight = FontWeight.w700,
      Color colour = _cardInk,
    }) => TextStyle(
      fontFamily: 'Roboto',
      fontSize: size * u,
      fontWeight: weight,
      color: colour,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Stack(
      children: [
        // A snowflake's sheen in the corner.
        Positioned(
          right: -30 * u,
          top: -40 * u,
          child: CustomPaint(size: Size.square(150 * u), painter: _Flake()),
        ),
        Positioned(
          left: 20 * u,
          top: 16 * u,
          child: Text('Toy Box', style: style(16, weight: FontWeight.w900)),
        ),
        Positioned(
          right: 20 * u,
          top: 18 * u,
          child: Text('GIFT CARD', style: style(10, colour: _cardDim)),
        ),
        // The chip.
        Positioned(
          left: 20 * u,
          top: 52 * u,
          child: Container(
            width: 38 * u,
            height: 28 * u,
            decoration: BoxDecoration(
              color: _gold,
              borderRadius: BorderRadius.circular(6 * u),
              border: Border.all(color: const Color(0xFFB98A2A)),
            ),
          ),
        ),
        Positioned(
          left: 20 * u,
          right: 20 * u,
          top: 94 * u,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              number,
              style: style(
                19,
                weight: FontWeight.w600,
              ).copyWith(letterSpacing: 1.5 * u),
            ),
          ),
        ),
        Positioned(
          left: 20 * u,
          bottom: 16 * u,
          right: 100 * u,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('CARD HOLDER', style: style(8, colour: _cardDim)),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style(12),
              ),
            ],
          ),
        ),
        Positioned(
          right: 20 * u,
          bottom: 16 * u,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('VALID THRU', style: style(8, colour: _cardDim)),
              Text(expiry, style: style(12)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Back extends StatelessWidget {
  final String cvv;
  final Size size;

  const _Back({required this.cvv, required this.size});

  @override
  Widget build(BuildContext context) {
    final u = size.width / cardWidth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 20 * u),
        // The magnetic strip.
        Container(height: 36 * u, color: const Color(0xFF1C1416)),
        SizedBox(height: 16 * u),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20 * u),
          child: Row(
            children: [
              // The signature strip, and the CVV in its white box.
              Expanded(
                child: Container(
                  height: 30 * u,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3EDE3),
                    borderRadius: BorderRadius.circular(4 * u),
                  ),
                ),
              ),
              SizedBox(width: 8 * u),
              Container(
                width: 56 * u,
                height: 30 * u,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFFFF),
                  borderRadius: BorderRadius.circular(4 * u),
                  border: Border.all(color: _gold, width: 2 * u),
                ),
                child: Text(
                  cvv.isEmpty ? '•••' : cvv,
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 14 * u,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF2B2A33),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        Padding(
          padding: EdgeInsets.fromLTRB(20 * u, 0, 20 * u, 14 * u),
          child: Text(
            'Good for every toy in the Toy Box. Keep it somewhere warm.',
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 8 * u,
              color: _cardDim,
            ),
          ),
        ),
      ],
    );
  }
}

/// A faint six-armed snowflake.
class _Flake extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x22FFFFFF)
      ..strokeWidth = size.width * 0.03
      ..strokeCap = StrokeCap.round;
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c, c + d * r, paint);
      for (final at in [0.45, 0.7]) {
        final p = c + d * r * at;
        for (final side in [-1.0, 1.0]) {
          final b = a + side * math.pi / 4;
          canvas.drawLine(
            p,
            p + Offset(math.cos(b), math.sin(b)) * r * 0.22,
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Flake old) => false;
}
