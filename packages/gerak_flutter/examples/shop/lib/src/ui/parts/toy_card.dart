import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../domain/catalogue.dart';
import '../look.dart';
import 'colour_dots.dart';

/// One toy in the carousel: its name and price, category and ages, blurb and colourways, and the
/// button that opens its product page.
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

  /// Opens the product page; no button when null.
  final VoidCallback? onLookCloser;

  const ToyCard({
    super.key,
    required this.toy,
    this.picked = false,
    this.size = 0,
    this.nameNode,
    this.priceNode,
    this.dotsFlight,
    this.onLookCloser,
  });

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final style = TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w800,
      color: look.ink,
    );
    final dots = ColourDots(colourways: toy.colourways);
    final flight = dotsFlight;
    final lookCloser = onLookCloser;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: look.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: picked ? look.accent : look.line,
          width: picked ? 2 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _moved(
                      nameNode,
                      Text(
                        toy.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _moved(
                  priceNode,
                  Text(formatPrice(toy.priceFor(size)), style: style),
                ),
                const SizedBox(width: 4),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${toy.category.label} · Ages ${toy.ages}',
              style: TextStyle(fontSize: 12, color: look.dim),
            ),
            const SizedBox(height: 8),
            Text(
              toy.blurb,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: look.ink, height: 1.3),
            ),
            const Spacer(),
            Row(
              children: [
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
                  _LookCloser(toy: toy, look: look, onTap: lookCloser),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _moved(GerakNode? node, Widget child) =>
      node == null ? child : Moved(node: node, child: child);
}

class _LookCloser extends StatelessWidget {
  final Toy toy;
  final ShopLook look;
  final VoidCallback onTap;

  const _LookCloser({
    required this.toy,
    required this.look,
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
          color: look.accent,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            'Look closer',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: look.onAccent,
            ),
          ),
        ),
      ),
    ),
  );
}
