import 'package:flutter/widgets.dart';

import '../domain/flavour.dart';

/// The demo's colours, in one place.
abstract final class Palette {
  static const ink = Color(0xFF3B2A1A);
  static const paper = Color(0xFFF6EFE4);
  static const white = Color(0xFFFFFFFF);
  static const glass = Color(0x59C8E4F0);
  static const glassEdge = Color(0xFF8FB6C9);
  static const lid = Color(0xFFB5651D);
  static const chip = Color(0x8C3C1E0A);
  static const crumb = Color(0xFFB3672B);

  static Color of(Flavour flavour) => switch (flavour) {
    Flavour.chocolate => const Color(0xFFC8874B),
    Flavour.oat => const Color(0xFFD9B77E),
    Flavour.ginger => const Color(0xFFB3672B),
    Flavour.matcha => const Color(0xFF9CB46A),
  };
}
