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

/// Multiplies [colour]'s alpha by [opacity] (clamped to `0..1`).
Color fadeColour(Color colour, double opacity) => opacity >= 1.0
    ? colour
    : colour.withValues(alpha: colour.a * opacity.clamp(0.0, 1.0));
