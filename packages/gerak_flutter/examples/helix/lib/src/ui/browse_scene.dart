import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/helix_geometry.dart';
import '../motion/helix_stage.dart';
import '../state/helix_controller.dart';
import 'card_layer.dart';

/// The helix the user turns: drag up or down, fling, scroll, or tap a card to bring it forward.
class BrowseScene extends StatelessWidget {
  const BrowseScene({super.key});

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<HelixStage>();
    final controller = context.read<HelixController>();
    final rise = context.read<HelixGeometry>().rise;
    // Dragging up brings the cards below to the front, so a later item.
    double items(double dy) => -dy / rise;
    return Listener(
      onPointerSignal: (signal) {
        if (signal is PointerScrollEvent && signal.scrollDelta.dy != 0) {
          controller.stepBy(signal.scrollDelta.dy > 0 ? 1 : -1);
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (d) => controller.dragBy(items(d.delta.dy)),
        onVerticalDragEnd: (d) =>
            controller.release(items(d.velocity.pixelsPerSecond.dy)),
        child: CardLayer(
          cards: stage.cards,
          itemBuilder: context.read<HelixItemBuilder>(),
          onTap: controller.focus,
        ),
      ),
    );
  }
}
