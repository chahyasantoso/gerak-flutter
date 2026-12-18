import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/shop_controller.dart';

/// The serif of the shop's masthead and headlines: Fraunces, bundled with the example under the
/// SIL Open Font License. The small print stays in the sans.
const serif = 'Fraunces';

/// The shop's colours in one look: its snowy Christmas night (dark mode) or its snowy winter day
/// (light mode), each with Christmas red, pine green and gold. Every screen takes its colours from
/// the look the shop shows, [ShopLook.of].
final class ShopLook {
  /// Whether this is the night look.
  final bool night;

  /// The page behind everything, and the panel under the shelf.
  final Color page;

  /// The sky over the shelf, from its top down.
  final Color skyTop, skyBottom;

  /// Text drawn straight on the sky, such as the note when the 3D shelf cannot start.
  final Color skyInk;

  /// Text, and the quieter text under it.
  final Color ink, dim;

  /// A card, its outline, a chip, and the red of a chosen chip or card with the text on it.
  final Color card, line, chip, accent, onAccent;

  /// The masthead's letters, their shadow, and the line under them.
  final Color signInk, signShadow, subtitle;

  /// The round buttons in the top bar, and their icons.
  final Color button, buttonInk;

  /// The shadow under the panel and the buttons.
  final Color shadow;

  /// The veil over the shelf and the sky while a product page is open, so the toy on its
  /// turntable stands out.
  final Color backdrop;

  /// The status bar's icons, over the sky: light at night, dark by day.
  final Brightness statusIcons;

  /// The navigation bar's icons, over the panel.
  final Brightness navigationIcons;

  const ShopLook._({
    required this.night,
    required this.page,
    required this.skyTop,
    required this.skyBottom,
    required this.skyInk,
    required this.ink,
    required this.dim,
    required this.card,
    required this.line,
    required this.chip,
    required this.accent,
    required this.onAccent,
    required this.signInk,
    required this.signShadow,
    required this.subtitle,
    required this.button,
    required this.buttonInk,
    required this.shadow,
    required this.backdrop,
    required this.statusIcons,
    required this.navigationIcons,
  });

  /// The Christmas night: a deep blue sky with the moon, and a midnight-blue panel.
  static const starryNight = ShopLook._(
    night: true,
    page: Color(0xFF131731),
    skyTop: Color(0xFF0F1B3D),
    skyBottom: Color(0xFF2B2F6B),
    skyInk: Color(0xFFF3F6FA),
    ink: Color(0xFFF4EEE2),
    dim: Color(0xFFA9A6BE),
    card: Color(0xFF232848),
    line: Color(0xFF3A3F66),
    chip: Color(0xFF2A2F55),
    accent: Color(0xFFE0434E),
    onAccent: Color(0xFFFFFFFF),
    signInk: Color(0xFFF6EFE3),
    signShadow: Color(0x33000000),
    subtitle: Color(0xFFE8B84A),
    button: Color(0xFF2E3563),
    buttonInk: Color(0xFFFFF4E0),
    shadow: Color(0x40000000),
    backdrop: Color(0x99070A1C),
    statusIcons: Brightness.light,
    navigationIcons: Brightness.light,
  );

  /// The snowy winter day: a pale blue sky with a low sun, and a warm cream panel.
  static const snowyDay = ShopLook._(
    night: false,
    page: Color(0xFFFFF8EE),
    skyTop: Color(0xFF86B5E3),
    skyBottom: Color(0xFFDDEBF8),
    skyInk: Color(0xFF2B2A33),
    ink: Color(0xFF1F1D24),
    dim: Color(0xFF746E78),
    card: Color(0xFFFFFFFF),
    line: Color(0xFFDCCFBC),
    chip: Color(0xFFF1E6D6),
    accent: Color(0xFFC8323C),
    onAccent: Color(0xFFFFFFFF),
    signInk: Color(0xFF1F1D24),
    signShadow: Color(0x00FFFFFF),
    subtitle: Color(0xFF1E6B3C),
    button: Color(0xFFFFFFFF),
    buttonInk: Color(0xFF2B2A33),
    shadow: Color(0x1F000000),
    backdrop: Color(0x731D2942),
    statusIcons: Brightness.dark,
    navigationIcons: Brightness.dark,
  );

  /// The look the shop shows; a widget that asks builds again when it changes.
  static ShopLook of(BuildContext context) =>
      context.select<ShopController, bool>((shop) => shop.state.night)
      ? starryNight
      : snowyDay;
}

/// Carries an inherited fade multiplier (`0..1`) down flat chrome subtrees (the shop's panel and
/// carousel cards) so their text, dividers, dots and pills fade directly by colour alpha without
/// allocating an offscreen `Canvas.saveLayer`.
class FadeScope extends InheritedWidget {
  final double opacity;

  const FadeScope({super.key, required this.opacity, required super.child});

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FadeScope>()?.opacity ?? 1.0;

  @override
  bool updateShouldNotify(FadeScope old) => old.opacity != opacity;
}

/// Multiplies [colour]'s alpha by [opacity] (clamped to `0..1`).
Color fadeColour(Color colour, double opacity) => opacity >= 1.0
    ? colour
    : colour.withValues(alpha: colour.a * opacity.clamp(0.0, 1.0));
