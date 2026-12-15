import 'package:material_ui/material_ui.dart';

import '../../domain/list_item.dart';
import '../palette.dart';

/// One item as a Material card with a list tile: its number, title, and a delete button when
/// [onDelete] is given.
class ItemCard extends StatelessWidget {
  final ListItem item;
  final VoidCallback? onDelete;

  const ItemCard({super.key, required this.item, this.onDelete});

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: Palette.item(item.id),
        foregroundColor: Palette.night,
        child: Text('${item.id}'),
      ),
      title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('Item ${item.id}'),
      trailing: onDelete == null
          ? null
          : IconButton(
              tooltip: 'Delete ${item.title}',
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
    ),
  );
}
