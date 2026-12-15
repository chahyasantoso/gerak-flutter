import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/landscape_controller.dart';
import 'landscape_frame.dart';
import 'palette.dart';

/// The scene fitted to the window. Pointer events are read in the scene's own 1280 x 720 pixels
/// and handed to the controller: moving shifts the far layers, a press on the pond starts rings
/// along a drag, and a press on the sky sends a gust.
class LandscapePage extends StatelessWidget {
  const LandscapePage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.read<LandscapeController>();
    return ColoredBox(
      color: Palette.night,
      child: Center(
        child: FittedBox(
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerHover: (event) => controller.moved(
              event.localPosition.dx,
              event.localPosition.dy,
            ),
            onPointerMove: (event) => controller.moved(
              event.localPosition.dx,
              event.localPosition.dy,
            ),
            onPointerDown: (event) => controller.pressed(
              event.localPosition.dx,
              event.localPosition.dy,
            ),
            onPointerUp: (_) => controller.released(),
            onPointerCancel: (_) => controller.released(),
            child: const LandscapeFrame(),
          ),
        ),
      ),
    );
  }
}
