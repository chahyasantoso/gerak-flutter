import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/card_shape.dart';
import '../state/helix_controller.dart';
import 'palette.dart';
import 'parts/pill_button.dart';

/// Previous and next, which card is in front, and the tour's switch.
class Controls extends StatelessWidget {
  const Controls({super.key});

  @override
  Widget build(BuildContext context) {
    final helix = context.watch<HelixController>();
    final shape = context.watch<CardShapeChoice>();
    // Wraps onto a second line when the window is too narrow for one.
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        PillButton(
          label: 'Previous',
          onTap: helix.canStepBack ? () => helix.stepBy(-1) : null,
        ),
        SizedBox(
          width: 72,
          child: Text(
            '${helix.focused + 1} of ${helix.count}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Palette.muted),
          ),
        ),
        PillButton(
          label: 'Next',
          onTap: helix.canStepOn ? () => helix.stepBy(1) : null,
        ),
        PillButton(
          label: helix.isTouring ? 'End tour' : 'Tour',
          onTap: helix.toggleTour,
        ),
        PillButton(
          label: shape.shape == CardShape.curved ? 'Flat' : 'Curved',
          onTap: shape.toggle,
        ),
      ],
    );
  }
}
