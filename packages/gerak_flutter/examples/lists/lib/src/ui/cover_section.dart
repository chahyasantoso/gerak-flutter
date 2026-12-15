import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/list_geometry.dart';
import '../domain/list_item.dart';
import '../motion/cover_stage.dart';
import '../state/lists_controller.dart';
import 'parts/item_card.dart';

/// A real `ListView` with its own layout, physics, keyboard and screen-reader support. gerak only
/// paints over it: the scroll offset drives each item's tilt, size and fade by its distance to the
/// middle.
class CoverSection extends StatefulWidget {
  const CoverSection({super.key});

  @override
  State<CoverSection> createState() => _CoverSectionState();
}

class _CoverSectionState extends State<CoverSection> {
  final _scroll = ScrollController();
  late final CoverStage _stage;

  @override
  void initState() {
    super.initState();
    _stage = context.read<CoverStage>()..scrollTo(0);
    _scroll.addListener(() => _stage.scrollTo(_scroll.offset));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = context.watch<ListsController>().items;
    final geometry = context.read<ListGeometry>();
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.maxHeight;
        _stage.resize(viewport);
        return ListView.builder(
          controller: _scroll,
          padding: EdgeInsets.symmetric(vertical: geometry.padding(viewport)),
          itemExtent: geometry.extent,
          itemCount: items.length,
          // Keeps each item's State, and so its node, with the item when the items above it change.
          findChildIndexCallback: (key) {
            final index = items.indexWhere((item) => ValueKey(item.id) == key);
            return index < 0 ? null : index;
          },
          itemBuilder: (context, index) => CoverTile(
            key: ValueKey(items[index].id),
            item: items[index],
            index: index,
          ),
        );
      },
    );
  }
}

/// One item of the cover flow, shown at its node's pose.
class CoverTile extends StatefulWidget {
  final ListItem item;
  final int index;

  const CoverTile({super.key, required this.item, required this.index});

  @override
  State<CoverTile> createState() => _CoverTileState();
}

class _CoverTileState extends State<CoverTile> {
  late final CoverStage _stage;
  late final GerakNode _node;

  @override
  void initState() {
    super.initState();
    _stage = context.read<CoverStage>();
    _node = _stage.attach(widget.item.id, widget.index);
  }

  @override
  void didUpdateWidget(CoverTile old) {
    super.didUpdateWidget(old);
    _stage.place(widget.item.id, widget.index);
  }

  @override
  void dispose() {
    _stage.detach(widget.item.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Moved(
    node: _node,
    child: ItemCard(item: widget.item),
  );
}
