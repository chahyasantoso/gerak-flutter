import 'package:flutter/widgets.dart';

/// The scene's size and the point every cookie and crumb is laid out on: the middle of the jar's floor.
abstract final class SceneGeometry {
  static const size = Size(260, 420);
  static const base = Offset(130, 390);
  static const cookie = 48.0;
  static const jar = Rect.fromLTWH(20, 190, 220, 230);
  static const lid = Rect.fromLTWH(-10, -18, 240, 18);

  /// [base] as an alignment of the scene's box, for a canvas origin.
  static Alignment get baseAlignment =>
      Alignment(base.dx / size.width * 2 - 1, base.dy / size.height * 2 - 1);

  /// The box a cookie is laid out in, centred on [base].
  static Rect get cookieBox =>
      Rect.fromCenter(center: base, width: cookie, height: cookie);
}
