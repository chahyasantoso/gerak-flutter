import 'package:material_ui/material_ui.dart';

import '../../domain/list_item.dart';
import '../palette.dart';

/// One item as a card on the helix: a Material card with its number and title.
class HelixFace extends StatelessWidget {
  final ListItem item;

  const HelixFace({super.key, required this.item});

  static const size = Size(220, 128);

  @override
  Widget build(BuildContext context) {
    final colour = Palette.item(item.id);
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
                child: Text('${item.id}'),
              ),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium?.copyWith(color: Palette.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
