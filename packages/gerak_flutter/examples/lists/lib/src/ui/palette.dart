import 'package:flutter/widgets.dart';

/// The demo's colours, in one place.
abstract final class Palette {
  static const night = Color(0xFF15131C);
  static const ink = Color(0xFFF4F1EA);
  static const muted = Color(0xFF9C97A8);
  static const seed = Color(0xFF7C6CF0);

  /// An item's colour by its id: hues walk around the wheel so neighbours differ.
  static Color item(int id) =>
      HSLColor.fromAHSL(1, (id * 37) % 360, 0.55, 0.6).toColor();
}
