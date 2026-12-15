import 'package:flutter/widgets.dart';

import '../../domain/flavour.dart';
import '../palette.dart';

/// A round cookie of [flavour] with two chocolate chips.
class CookieFace extends StatelessWidget {
  final Flavour flavour;

  const CookieFace({super.key, required this.flavour});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Palette.of(flavour),
      shape: BoxShape.circle,
    ),
    child: const Stack(
      children: [
        Positioned(left: 14, top: 12, width: 12, height: 10, child: _Chip()),
        Positioned(left: 26, top: 22, width: 9, height: 8, child: _Chip()),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: Palette.chip, shape: BoxShape.circle),
  );
}
