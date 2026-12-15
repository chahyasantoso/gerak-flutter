import 'package:flutter/widgets.dart';

import '../palette.dart';

/// The demo's card for item [index]: a coloured panel with its number.
class CardFace extends StatelessWidget {
  final int index;

  const CardFace({super.key, required this.index});

  static const size = Size(180, 112);

  @override
  Widget build(BuildContext context) {
    final colour = Palette.card(index);
    return Container(
      width: size.width,
      height: size.height,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colour, Color.lerp(colour, Palette.night, 0.45)!],
        ),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${index + 1}'.padLeft(2, '0'),
            style: const TextStyle(
              color: Palette.ink,
              fontSize: 34,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
          Text(
            'Card ${index + 1}',
            style: const TextStyle(color: Palette.ink, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
