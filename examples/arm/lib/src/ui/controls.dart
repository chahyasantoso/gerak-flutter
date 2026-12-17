import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/spot.dart';
import '../state/arm_controller.dart';
import 'parts/pill_button.dart';

/// A button for each spot, and one to let the ball wander.
class Controls extends StatelessWidget {
  const Controls({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ArmController>();
    final ready = !controller.isLoading && controller.loadError == null;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final spot in Spot.values)
          PillButton(
            key: ValueKey<String>('spot ${spot.name}'),
            label: spot.label,
            selected: controller.spot == spot,
            onTap: ready ? () => controller.reachFor(spot) : null,
          ),
        PillButton(
          key: const ValueKey<String>('wander'),
          label: 'Wander',
          selected: controller.isWandering,
          onTap: ready ? controller.wander : null,
        ),
      ],
    );
  }
}
