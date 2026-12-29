import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../domain/catalogue.dart';
import '../look.dart';

/// The hero tag of toy [id]'s colour dots, which fly from its card to its product page.
Object dotsTag(String id) => 'dots $id';

/// A toy's colourways as a row of round swatches [size] px across, a third of that apart. With
/// [onChoose] each one is a button, and [chosen] wears a ring.
class ColourDots extends StatelessWidget {
  final List<Colourway> colourways;
  final double size;
  final int? chosen;
  final double opacity;
  final ValueChanged<int>? onChoose;

  const ColourDots({
    super.key,
    required this.colourways,
    this.size = 18,
    this.chosen,
    this.opacity = 1.0,
    this.onChoose,
  });

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final ring = (size / 10).clamp(1.0, 3.0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, colourway) in colourways.indexed)
          Padding(
            padding: EdgeInsets.only(
              right: i == colourways.length - 1 ? 0 : size / 3,
            ),
            child: _dot(i, colourway, look, ring),
          ),
      ],
    );
  }

  Widget _dot(int i, Colourway colourway, ShopLook look, double ring) {
    final picked = chosen == i;
    final swatch = SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fadeColour(Color(0xFF000000 | colourway.rgb), opacity),
          shape: BoxShape.circle,
          border: Border.all(
            color: fadeColour(
              picked ? look.accent : const Color(0x22000000),
              opacity,
            ),
            width: picked ? ring : 1,
          ),
        ),
        child: picked
            ? Padding(
                padding: EdgeInsets.all(ring),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: fadeColour(look.page, opacity),
                      width: ring,
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
    final choose = onChoose;
    if (choose == null) return swatch;
    return Semantics(
      button: true,
      selected: picked,
      label: colourway.name,
      child: GestureDetector(
        key: ValueKey<String>('colour $i'),
        behavior: HitTestBehavior.opaque,
        onTap: () => choose(i),
        child: swatch,
      ),
    );
  }
}

/// The dots' flight between the card and the page: the page's own dots, scaled to the flying box,
/// spinning on [node]'s pose as they go.
HeroFlightShuttleBuilder spinningDots(GerakNode node) =>
    (context, animation, direction, from, to) {
      final hero = (direction == HeroFlightDirection.push ? to : from).widget;
      return Moved(
        node: node,
        selfFade: true,
        child: FittedBox(child: RepaintBoundary(child: (hero as Hero).child)),
      );
    };
