import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../domain/catalogue.dart';
import '../../motion/product_stage.dart' show cardPriceSize;
import '../look.dart';
import '../type.dart';
import 'colour_dots.dart';
import 'wave_title.dart';

/// One toy as a magazine page in the carousel: the name as a serif headline, two lines of
/// standfirst, then the price and the colourways. No card: the page stands over the stage, as print
/// does.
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

  /// The node of the page's headline, which drifts as the page is swiped; still when null.
  final GerakNode? headline;

  /// The card's own node, for a headline whose letters turn black one after another with the swipe
  /// (see [WaveTitle]); the headline fades with the rest of the card when null.
  final GerakNode? page;

  const ToyCard({
    super.key,
    required this.toy,
    this.picked = false,
    this.size = 0,
    this.nameNode,
    this.priceNode,
    this.dotsFlight,
    this.headline,
    this.page,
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _movedFade(
            headline,
            1,
            (opacity) => Align(
              alignment: Alignment.centerLeft,
              child: _movedFade(nameNode, opacity, (opacity) {
                final text = _name(look, opacity: opacity, fade: fade);
                return nameNode == null
                    ? text
                    : FlightSpot(tag: 'name ${toy.id}', child: text);
              }),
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
            ],
          ),
        ],
      ),
    );
  }

  /// The name, drawn [opacity] strong while it flies; a name that does not wave is also as faint as
  /// the card, by [fade].
  Widget _name(ShopLook look, {required double opacity, required double fade}) {
    final (headline, page) = (this.headline, this.page);
    return headline != null && page != null
        ? WaveTitle(
            toy.name,
            headline: headline,
            page: page,
            colour: fadeColour(look.ink, opacity),
          )
        : Text(
            toy.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: cardNameStyle(fadeColour(look.ink, opacity * fade)),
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
