import 'package:flutter/widgets.dart';

/// The scene's colours, from the web version.
abstract final class Palette {
  static const night = Color(0xFF0C0D18);
  static const star = Color(0xFFFFF3D6);
  static const ink = Color(0xFF141224);
  static const shadow = Color(0xFF0C0D1B);
  static const torii = Color(0xFFA82D2D);
  static const frame = Color(0xFF181529);
  static const hub = Color(0xFFE8A33D);
  static const crank = Color(0xFFF0B65A);
  static const hint = Color(0x73FFE8CE);

  static const sky = [
    Color(0xFF121329),
    Color(0xFF282046),
    Color(0xFF663256),
    Color(0xFFC4514E),
    Color(0xFFEE8D59),
    Color(0xFFF8CB86),
    Color(0xFF2C223E),
    Color(0xFF131426),
  ];
  static const skyStops = [0.0, 0.22, 0.43, 0.58, 0.69, 0.75, 0.76, 1.0];

  static const lake = [
    Color(0xFF663B52),
    Color(0xFF352745),
    Color(0xFF1A1930),
    Color(0xFF0D0E1C),
  ];
  static const lakeStops = [0.0, 0.32, 0.7, 1.0];
}
