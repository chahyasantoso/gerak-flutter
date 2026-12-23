import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../domain/catalogue.dart';
import '../../motion/product_stage.dart' show cardNameSize, cardPriceSize;
import '../look.dart';
import '../picture_fade.dart';
import 'colour_dots.dart';

/// One toy as a magazine page in the carousel: the name as a serif headline, two lines of
/// standfirst, then the price, the colourways and a button to its product page. No card: the page
/// stands over the stage, as print does.
class ToyCard extends StatelessWidget {
  final Toy toy;
  final bool picked;

  /// The size chosen for the toy, whose price the card shows: the price that flies to the
  /// product page's header and back.
  final int size;

  /// The nodes of the name and price, which fly to the product page's header; none when null.
  final GerakNode? nameNode;
  final GerakNode? priceNode;

  /// Whether the colour dots fly to the product page: only the card in the middle's do.
  final GerakNode? dotsFlight;

  /// The node of the page's headline, which rises as the page comes to the middle; still when
  /// null.
  final GerakNode? headline;

  /// Opens the product page; no link when null.
  final VoidCallback? onLookCloser;

  const ToyCard({
    super.key,
    required this.toy,
    this.picked = false,
    this.size = 0,
    this.nameNode,
    this.priceNode,
    this.dotsFlight,
    this.headline,
    this.onLookCloser,
  });

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final fade = FadeScope.of(context);
    final dots = ColourDots(
      colourways: toy.colourways,
      size: 14,
      opacity: fade,
    );
    final flight = dotsFlight;
    final lookCloser = onLookCloser;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The headline rises from behind a mask at its foot; it may drift sideways past it.
          ClipRect(
            clipper: const _BelowOnly(),
            child: _movedFade(
              headline,
              fade,
              (headlineFade) => Align(
                alignment: Alignment.centerLeft,
                child: _movedFade(nameNode, headlineFade, (nameFade) {
                  final text = Text(
                    toy.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: serif,
                      fontSize: cardNameSize,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.4,
                      height: 1.15,
                      color: fadeColour(look.ink, nameFade),
                    ),
                  );
                  return nameNode == null
                      ? text
                      : FlightSpot(tag: 'name ${toy.id}', child: text);
                }),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            toy.blurb,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              color: fadeColour(look.dim, fade),
              height: 1.4,
            ),
          ),
          const Spacer(),
          SizedBox(
            height: 1,
            child: ColoredBox(color: fadeColour(look.line, fade)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _movedFade(priceNode, fade, (priceFade) {
                final text = Text(
                  formatPrice(toy.priceFor(size)),
                  style: TextStyle(
                    fontFamily: serif,
                    fontSize: cardPriceSize,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                    color: fadeColour(look.ink, priceFade),
                  ),
                );
                return priceNode == null
                    ? text
                    : FlightSpot(tag: 'price ${toy.id}', child: text);
              }),
              const SizedBox(width: 14),
              if (flight == null)
                dots
              else
                Hero(
                  tag: dotsTag(toy.id),
                  transitionOnUserGestures: true,
                  flightShuttleBuilder: spinningDots(flight),
                  child: dots,
                ),
              const Spacer(),
              if (lookCloser != null)
                _LookCloser(
                  toy: toy,
                  look: look,
                  fade: fade,
                  onTap: lookCloser,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _movedFade(
    GerakNode? node,
    double parentFade,
    Widget Function(double fade) build, {
    Alignment alignment = Alignment.center,
  }) => node == null
      ? build(parentFade)
      : Moved(
          node: node,
          alignment: alignment,
          selfFade: true,
          builder: (context, _, _) => build(parentFade * node.opacity),
        );
}

/// Clips only below the box, so a headline rising from under it is hidden there, while its drift
/// sideways and its letters' tops are not cut.
class _BelowOnly extends CustomClipper<Rect> {
  const _BelowOnly();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-size.width, -size.height, size.width * 2, size.height);

  @override
  bool shouldReclip(_BelowOnly oldClipper) => false;
}

/// The button to the product page, in the accent.
class _LookCloser extends StatelessWidget {
  final Toy toy;
  final ShopLook look;
  final double fade;
  final VoidCallback onTap;

  const _LookCloser({
    required this.toy,
    required this.look,
    required this.fade,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Look closer at the ${toy.name}',
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey<String>('look closer ${toy.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fadeColour(look.accent, fade),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          // The button shows through its words as the page fades.
          child: FadesApart(
            child: Text(
              'Look closer',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: fadeColour(look.onAccent, fade),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
