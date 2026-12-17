import 'package:material_ui/material_ui.dart';

import 'look.dart';

/// The Material theme of a shop look, so Material widgets (fields, switches, buttons) wear the
/// shop's colours: the Christmas red is the primary colour, the page and cards are its surfaces,
/// and fields are filled cards with round corners that turn red when focused.
ThemeData shopTheme(ShopLook look) => look.night ? _night : _day;

/// Material's scrolling, except that on Android an overscroll glows instead of stretching. A
/// stretch moves the content with a transform of its own, under the gerak nodes that are placed
/// and moved in it, so a flyer aimed at a header would miss it.
class ShopScrollBehavior extends MaterialScrollBehavior {
  const ShopScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => switch (getPlatform(context)) {
    TargetPlatform.android ||
    TargetPlatform.fuchsia => GlowingOverscrollIndicator(
      axisDirection: details.direction,
      color: Theme.of(context).colorScheme.secondary,
      child: child,
    ),
    _ => child,
  };
}

final ThemeData _night = _themeOf(ShopLook.starryNight);
final ThemeData _day = _themeOf(ShopLook.snowyDay);

ThemeData _themeOf(ShopLook look) {
  final error = look.night ? const Color(0xFFFF8F8F) : const Color(0xFFB3261E);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: look.accent,
        brightness: look.night ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: look.accent,
        onPrimary: look.onAccent,
        secondary: look.subtitle,
        onSecondary: look.page,
        surface: look.page,
        onSurface: look.ink,
        onSurfaceVariant: look.dim,
        surfaceContainerLowest: look.card,
        surfaceContainerLow: look.card,
        surfaceContainer: look.card,
        surfaceContainerHigh: look.chip,
        surfaceContainerHighest: look.chip,
        outline: look.dim,
        outlineVariant: look.line,
        error: error,
        onError: look.page,
        shadow: look.shadow,
      );
  OutlineInputBorder edge(Color colour, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colour, width: width),
      );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Roboto',
    scaffoldBackgroundColor: look.page,
    inputDecorationTheme: InputDecorationThemeData(
      floatingLabelBehavior: FloatingLabelBehavior.always,
      filled: true,
      fillColor: look.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: edge(look.line),
      enabledBorder: edge(look.line),
      focusedBorder: edge(look.accent, 2),
      errorBorder: edge(error),
      focusedErrorBorder: edge(error, 2),
      labelStyle: TextStyle(color: look.dim),
      hintStyle: TextStyle(color: look.dim.withValues(alpha: 0.7)),
      errorStyle: TextStyle(color: error, fontWeight: FontWeight.w600),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        shape: const StadiumBorder(),
        // A button's style replaces the text style around it, so it names the font itself.
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: look.accent,
      selectionHandleColor: look.accent,
      selectionColor: look.accent.withValues(alpha: 0.3),
    ),
  );
}
