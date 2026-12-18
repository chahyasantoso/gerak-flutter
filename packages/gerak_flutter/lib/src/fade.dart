import 'package:flutter/widgets.dart';

/// Carries an inherited fade multiplier (`0..1`) down flat chrome subtrees so text, dividers, dots
/// and fills can fade directly by colour alpha via [fadeColour] alongside `Moved(selfFade: true)`
/// without allocating an offscreen `Canvas.saveLayer`.
class FadeScope extends InheritedWidget {
  final double opacity;

  const FadeScope({super.key, required this.opacity, required super.child});

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FadeScope>()?.opacity ?? 1.0;

  @override
  bool updateShouldNotify(FadeScope old) => old.opacity != opacity;
}

/// [style] with its colour, its decoration's colour and its shadows' colours faded by [opacity], for
/// text in a [FadeScope]. A colour the style leaves to the text around it is not faded: give it one.
TextStyle fadeTextStyle(TextStyle style, double opacity) {
  if (opacity >= 1.0) return style;
  final colour = style.color;
  final decoration = style.decorationColor;
  return style.copyWith(
    color: colour == null ? null : fadeColour(colour, opacity),
    decorationColor: decoration == null
        ? null
        : fadeColour(decoration, opacity),
    shadows: style.shadows == null
        ? null
        : [
            for (final shadow in style.shadows!)
              Shadow(
                color: fadeColour(shadow.color, opacity),
                offset: shadow.offset,
                blurRadius: shadow.blurRadius,
              ),
          ],
  );
}

/// Multiplies [colour]'s alpha by [opacity] (clamped to `0..1`).
Color fadeColour(Color colour, double opacity) => opacity >= 1.0
    ? colour
    : colour.withValues(alpha: colour.a * opacity.clamp(0.0, 1.0));
