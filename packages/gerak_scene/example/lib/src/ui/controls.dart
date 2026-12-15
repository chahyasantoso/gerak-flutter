import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/layout.dart';
import '../state/blocks_controller.dart';
import 'parts/pill_button.dart';

/// The layout buttons and the pick buttons.
class Controls extends StatelessWidget {
  const Controls({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BlocksController>();
    final ready = !controller.isLoading && controller.loadError == null;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final layout in Layout.values)
          PillButton(
            key: ValueKey<String>('layout ${layout.name}'),
            label: layout.label,
            selected: controller.layout == layout,
            onTap: ready ? () => controller.arrange(layout) : null,
          ),
        PillButton(
          key: const ValueKey<String>('pick'),
          label: 'Lift next',
          onTap: ready ? controller.pickNext : null,
        ),
        PillButton(
          key: const ValueKey<String>('drop'),
          label: 'Drop',
          onTap: ready && controller.picked != null ? controller.drop : null,
        ),
      ],
    );
  }
}
