import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/jar_controller.dart';
import 'parts/pill_button.dart';

/// Add, Remove and Seal, each live only when the jar's state allows it.
class Controls extends StatelessWidget {
  const Controls({super.key});

  @override
  Widget build(BuildContext context) {
    final jar = context.watch<JarController>();
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        PillButton(label: 'Add', onTap: jar.canAdd ? jar.add : null),
        PillButton(label: 'Remove', onTap: jar.canTake ? jar.take : null),
        PillButton(label: jar.isSealed ? 'Open' : 'Seal', onTap: jar.toggleLid),
      ],
    );
  }
}
