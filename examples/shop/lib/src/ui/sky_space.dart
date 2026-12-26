import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../motion/sky.dart' show skyHeight, skyWidth;

/// A canvas in the sky's own space (see `sky.dart`), fitted over the whole of its box: its sides or
/// its top and bottom are cropped.
class SkySpace extends StatelessWidget {
  /// What is drawn there, in the sky's px.
  final CanvasWriter<Object> writer;

  const SkySpace({super.key, required this.writer});

  @override
  Widget build(BuildContext context) => ClipRect(
    child: FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: skyWidth,
        height: skyHeight,
        child: RepaintBoundary(child: GerakCanvas(writer: writer)),
      ),
    ),
  );
}
