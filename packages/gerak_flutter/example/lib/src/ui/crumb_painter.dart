import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../motion/jar_stage.dart';
import 'palette.dart';

final _crumbPaint = Paint()..color = Palette.crumb;
final _crumbShape = RRect.fromRectAndRadius(
  Rect.fromCenter(center: Offset.zero, width: 8, height: 8),
  const Radius.circular(2),
);

/// Draws one crumb, a small rounded square, centred on its pose.
void drawCrumb(Canvas canvas, Crumb crumb, Pose pose) =>
    canvas.drawRRect(_crumbShape, _crumbPaint);
