import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../domain/catalogue.dart';
import '../../motion/product_stage.dart' show cardPriceSize;
import '../look.dart';
import '../letter_sheet.dart';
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

  /// The letters the headline is drawn with while they grow bolder or lighter with the swipe;
  /// they keep their weight when null.
  final LetterSheet? letters;

  const ToyCard({
    super.key,
    required this.toy,
    this.picked = false,
    this.size = 0,
    this.nameNode,
    this.priceNode,
    this.dotsFlight,
    this.headline,
    this.letters,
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
            fade,
            (headlineFade) => Align(
              alignment: Alignment.centerLeft,
              child: _movedFade(nameNode, headlineFade, (nameFade) {
                final text = _name(look, nameFade);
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

  Widget _name(ShopLook look, double fade) {
    final (headline, letters) = (this.headline, this.letters);
    final waves = headline != null && letters != null;
    final text = Text(
      toy.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      // The wave fades the letters it draws itself.
      style: cardNameStyle(waves ? look.ink : fadeColour(look.ink, fade)),
    );
    return waves
        ? WaveTitle(
            toy.name,
            headline: headline,
            sheet: letters,
            colour: look.ink,
            opacity: fade,
            child: text,
          )
        : text;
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
