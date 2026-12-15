import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/helix_geometry.dart';
import '../motion/helix_stage.dart';
import '../state/helix_controller.dart';
import 'helix_cards.dart';

/// The helix the user turns: drag up or down, fling, scroll, or tap a card to bring it forward.
class BrowseScene extends StatelessWidget {
  const BrowseScene({super.key});

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<HelixStage>();
    final controller = context.read<HelixController>();
    final rise = context.read<HelixGeometry>().rise;
    // Later cards sit higher, so dragging down brings the card above to the front: a later item.
    double items(double dy) => dy / rise;
    return Listener(
      onPointerSignal: (signal) {
        if (signal is PointerScrollEvent && signal.scrollDelta.dy != 0) {
          // The wheel moves the helix the way a drag does: wheel up pulls it down, to a later card.
          controller.stepBy(signal.scrollDelta.dy < 0 ? 1 : -1);
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (d) => controller.dragBy(items(d.delta.dy)),
        onVerticalDragEnd: (d) =>
            controller.release(items(d.velocity.pixelsPerSecond.dy)),
        child: HelixCards(cards: stage.cards, onTap: controller.focus),
      ),
    );
  }
}
