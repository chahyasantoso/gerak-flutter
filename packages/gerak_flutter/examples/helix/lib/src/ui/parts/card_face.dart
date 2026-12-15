import 'package:material_ui/material_ui.dart';

import '../palette.dart';

/// The demo's card for item [index]: a Material [Card] with its number, a title and a subtitle.
class CardFace extends StatelessWidget {
  final int index;

  const CardFace({super.key, required this.index});

  static const size = Size(196, 128);

  @override
  Widget build(BuildContext context) {
    final colour = Palette.card(index);
    final text = Theme.of(context).textTheme;
    return SizedBox.fromSize(
      size: size,
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 6,
        clipBehavior: Clip.antiAlias,
        color: Color.lerp(colour, Palette.night, 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0x33FFFFFF)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: colour,
                foregroundColor: Palette.night,
                child: Text(
                  '${index + 1}'.padLeft(2, '0'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Card ${index + 1}',
                    style: text.titleMedium?.copyWith(color: Palette.ink),
                  ),
                  Text(
                    'Item ${index + 1} on the helix',
                    style: text.bodySmall?.copyWith(color: Palette.muted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
