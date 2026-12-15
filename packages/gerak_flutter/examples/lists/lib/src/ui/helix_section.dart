import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/helix_geometry.dart';
import '../motion/helix_stage.dart';
import '../state/lists_controller.dart';
import 'parts/helix_face.dart';
import 'snap_physics.dart';

/// The helix, turned by a real scroll view laid over it. The scroll view draws nothing: its content
/// is one empty box as tall as the helix is long, so drags, flings, the mouse wheel and the keyboard
/// all scroll with the platform's own physics, snapping to an item. Its offset, in items, is the
/// helix's spin. The cards paint in item order, each over every card before it, as a list's items
/// stack, wherever the helix has turned them.
class HelixSection extends StatefulWidget {
  const HelixSection({super.key});

  @override
  State<HelixSection> createState() => _HelixSectionState();
}

class _HelixSectionState extends State<HelixSection> {
  final _scroll = ScrollController();
  late final HelixStage _stage;
  late final double _rise;

  @override
  void initState() {
    super.initState();
    _stage = context.read<HelixStage>()..scrollTo(0);
    _rise = context.read<HelixGeometry>().rise;
    _scroll.addListener(() => _stage.scrollTo(_scroll.offset / _rise));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = context.watch<ListsController>().items;
    final cards = context.watch<HelixStage>().cards;
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          IgnorePointer(
            child: SizedBox.expand(
              child: Perspective(
                distance: 900,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    for (final card in [
                      ...cards,
                    ]..sort((a, b) => a.index.compareTo(b.index)))
                      if (card.index < items.length)
                        Moved(
                          key: ObjectKey(card.node),
                          node: card.node,
                          child: HelixFace(item: items[card.index]),
                        ),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: SingleChildScrollView(
              key: const Key('helix scroller'),
              controller: _scroll,
              physics: SnapPhysics(extent: _rise),
              child: SizedBox(
                height:
                    constraints.maxHeight +
                    (items.length - 1).clamp(0, items.length) * _rise,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
