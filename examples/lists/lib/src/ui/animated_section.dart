import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/list_geometry.dart';
import '../domain/list_item.dart';
import '../motion/list_stage.dart';
import '../state/lists_controller.dart';
import 'parts/item_card.dart';

/// A plain `ListView.builder`. Each item's State owns a gerak node for as long as the list keeps it,
/// so items spring in when built, fly out when deleted, and slide when a neighbour comes or goes.
class AnimatedSection extends StatelessWidget {
  const AnimatedSection({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ListsController>();
    final items = controller.items;
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemExtent: context.read<ListGeometry>().extent,
      itemCount: items.length,
      // Keeps each item's State, and so its node, with the item when the items above it change.
      findChildIndexCallback: (key) {
        final index = items.indexWhere((item) => ValueKey(item.id) == key);
        return index < 0 ? null : index;
      },
      itemBuilder: (context, index) {
        final item = items[index];
        return EnteringTile(
          key: ValueKey(item.id),
          item: item,
          leaving: controller.isLeaving(item.id),
        );
      },
    );
  }
}

/// One item of the animated list, shown at its node's pose.
class EnteringTile extends StatefulWidget {
  final ListItem item;

  /// Whether the item is being thrown out, so it takes no taps.
  final bool leaving;

  const EnteringTile({super.key, required this.item, required this.leaving});

  @override
  State<EnteringTile> createState() => _EnteringTileState();
}

class _EnteringTileState extends State<EnteringTile> {
  late final ListStage _stage;
  late final GerakNode _node;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ListStage>();
    _node = _stage.attach(widget.item.id);
  }

  @override
  void dispose() {
    _stage.detach(widget.item.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Moved(
    node: _node,
    child: IgnorePointer(
      ignoring: widget.leaving,
      child: ItemCard(
        item: widget.item,
        onDelete: () => context.read<ListsController>().remove(widget.item.id),
      ),
    ),
  );
}
