import 'package:flutter/widgets.dart';

/// The demo's colours, in one place.
abstract final class Palette {
  static const night = Color(0xFF15131C);
  static const ink = Color(0xFFF4F1EA);
  static const muted = Color(0xFF9C97A8);
  static const button = Color(0xFF2B2735);

  /// A card's colour: hues walk around the wheel so neighbours differ.
  static Color card(int index) =>
      HSLColor.fromAHSL(1, (index * 37) % 360, 0.55, 0.58).toColor();
}
