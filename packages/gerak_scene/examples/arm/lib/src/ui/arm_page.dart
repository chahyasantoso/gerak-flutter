import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/arm_controller.dart';
import 'arm_view.dart';
import 'controls.dart';
import 'palette.dart';

/// The page: the 3D view behind, a title on top and the buttons at the bottom.
class ArmPage extends StatelessWidget {
  const ArmPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ArmController>();
    final error = controller.loadError;
    return ColoredBox(
      color: Palette.night,
      child: Stack(
        children: [
          const Positioned.fill(child: ArmView()),
          const Positioned(
            top: 20,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Column(
                children: [
                  Text(
                    'Reach',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Palette.text, fontSize: 22),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Tap anywhere to send the ball there',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Palette.dim, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          if (error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'The 3D view could not start: $error\n'
                  'Run with --enable-flutter-gpu, or turn Flutter GPU on in the runner.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Palette.dim, fontSize: 14),
                ),
              ),
            ),
          const Positioned(left: 16, right: 16, bottom: 24, child: Controls()),
        ],
      ),
    );
  }
}
