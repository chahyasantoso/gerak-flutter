import 'package:flutter/widgets.dart';

import '../../domain/catalogue.dart';
import '../look.dart';

/// One toy in the carousel: its name and price, category and ages, blurb and colourways.
class ToyCard extends StatelessWidget {
  final Toy toy;
  final bool picked;

  const ToyCard({super.key, required this.toy, this.picked = false});

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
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
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    toy.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: look.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatPrice(toy.price),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: look.ink,
                  ),
                ),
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
                for (final colourway in toy.colourways)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: SizedBox.square(
                      dimension: 18,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xFF000000 | colourway.rgb),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0x22000000)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
