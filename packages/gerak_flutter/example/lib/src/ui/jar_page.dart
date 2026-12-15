import 'package:flutter/widgets.dart';

import 'controls.dart';
import 'scene.dart';

/// The controls above the scene, centred.
class JarPage extends StatelessWidget {
  const JarPage({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 24,
      children: [Controls(), Scene()],
    ),
  );
}
